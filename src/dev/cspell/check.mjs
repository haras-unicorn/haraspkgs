// cspell:ignore qzcomment qzlisted qzoverridden

// JavaScript and not Nushell, because only the libraries of cspell read files,
// configs and comments exactly the way cspell does.

import { execFileSync } from "node:child_process";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

await main(JSON.parse(process.argv[2]));

// Checks the spelling, and that every word cspell was told about is listed in
// the narrowest place that covers all of its uses: a comment, an override or
// the config. Proposes the comments and the config that would be right.
async function main({ cspell, lintOptions, tools, ...rules }) {
  const app = await load(cspell, "cspell/dist/esm/index.js");
  const library = await load(cspell, "cspell-lib/dist/index.js");

  await checkLibrary(library);

  const loader = library.createConfigLoader();
  const config = await findConfig(loader, ".");
  // The config is generated, and listing a word in it is not using it. cspell
  // would also report the words of overrides in it.
  const { files, misspelled } = await lint(app, {
    ...lintOptions,
    exclude: [lintOptions.exclude ?? [], config?.path ?? []].flat(),
  });

  const others = await otherConfigs(loader, files, config?.path);
  if (others.length > 0) {
    report(
      others.map(
        (other) =>
          `${other}: there can only be one cspell config, ` +
          "use an override in it instead",
      ),
    );
    return;
  }

  const configPath = config?.path ?? "cspell.yaml";
  const settings = config
    ? await library.resolveConfigFileImports(config.file)
    : {};

  const listed = new Map();
  const used = new Map();

  for (const file of files) {
    const text = await readFile(file, "utf8");
    const { inComments, unknown } = await checkWithoutLists(
      library,
      file,
      text,
      settings,
    );
    for (const word of inComments) {
      list(listed, word, commentPlace(file));
    }
    for (const { word, line } of unknown) {
      use(used, word, file, line);
    }
  }

  const overrides = wordOverrides(library, settings, files, configPath);
  for (const { words, place } of overrides) {
    for (const word of words) {
      list(listed, word, place);
    }
  }
  for (const word of listedWords(config?.file.settings)) {
    list(listed, word, configPath);
  }
  const placements = place(listed, used, {
    ...rules,
    overrides,
    config: configPath,
  });
  const comments = proposedComments(files, placements, used);
  const proposed = proposedSettings(
    config?.file.settings,
    configPath,
    overrides,
    placements,
  );

  // a word that is about to be moved is not a spelling mistake
  const moving = new Set(
    placements
      .filter(({ current, expected }) => current.join() !== expected.join())
      .map(({ key }) => key),
  );
  const mistakes = misspelled
    .filter(({ word }) => !moving.has(keyOf(word)))
    .map(({ message }) => message);

  report([
    ...section("Spelling", mistakes),
    ...section("Comments to add or change", comments),
    ...(proposed ? [await settingsSnippet(proposed, tools)] : []),
  ]);
}

// Where every listed word is, and where it should be.
function place(listed, used, rules) {
  return [...listed].map(([key, { word, places }]) => {
    const current = [...places].sort();
    // patterns and forbidden words are not words to place
    const expected = /[*!~+]/.test(word)
      ? current
      : expectedPlaces([...(used.get(key)?.keys() ?? [])].sort(), rules);

    return { key, word, current, expected };
  });
}

function expectedPlaces(
  files,
  { sharedFiles, filesWithoutComments, overrides, config },
) {
  if (files.length === 0) {
    return [];
  }

  const canComment = files.every(
    (file) =>
      !filesWithoutComments.some((glob) =>
        path.matchesGlob(path.basename(file), glob),
      ),
  );
  if (files.length < sharedFiles && canComment) {
    return files.map(commentPlace);
  }

  const narrowest = overrides
    .filter((override) => files.every((file) => override.covers.has(file)))
    .sort((left, right) => left.covers.size - right.covers.size)[0];

  return [narrowest?.place ?? config];
}

function proposedComments(files, placements, used) {
  return files.flatMap((file) => {
    const here = commentPlace(file);
    const current = placements.filter((word) => word.current.includes(here));
    const expected = placements.filter((word) => word.expected.includes(here));

    const keys = (words) =>
      words
        .map((word) => word.key)
        .sort()
        .join();
    if (keys(current) === keys(expected)) {
      return [];
    }

    if (expected.length === 0) {
      return [`${file}: remove the ignore comment`];
    }

    const line = Math.min(
      ...expected.map((word) => used.get(word.key).get(file)),
    );

    return [`${file}:${line}`, `  ${directive("ignore")} ${words(expected)}`];
  });
}

// The settings of the config with every word in its place, or nothing when
// they are already like that.
function proposedSettings(settings, configPath, overrides, placements) {
  const listPlaces = new Set([configPath, ...overrides.map((o) => o.place)]);
  const moved = placements.some(
    ({ current, expected }) =>
      current.join() !== expected.join() &&
      [...current, ...expected].some((place) => listPlaces.has(place)),
  );
  if (!moved) {
    return undefined;
  }

  const withWords = (list, place) => {
    const rest = { ...list };
    delete rest.words;
    delete rest.ignoreWords;

    return {
      ...rest,
      words: placements
        .filter((word) => word.expected.includes(place))
        .map((word) => word.word)
        .sort((left, right) => left.localeCompare(right)),
    };
  };

  const proposed = withWords(settings, configPath);
  if (settings?.overrides) {
    let next = 0;
    proposed.overrides = settings.overrides.map((override) =>
      takesWords(override)
        ? withWords(override, overrides[next++].place)
        : override,
    );
  }

  return proposed;
}

async function settingsSnippet(settings, { nix, nixfmt }) {
  // what would end or interpolate a Nix indented string
  const json = JSON.stringify(settings)
    .replaceAll("''", "'''")
    .replaceAll("${", "''${");

  const expression = execFileSync(
    nix,
    [
      "--extra-experimental-features",
      "nix-command",
      "eval",
      "--store",
      "dummy://",
      "--expr",
      `builtins.fromJSON ''${json}''`,
    ],
    // a check has no daemon to talk to, and does not need one
    {
      encoding: "utf8",
      stdio: "pipe",
      env: { ...process.env, NIX_REMOTE: "" },
    },
  );
  const formatted = execFileSync(nixfmt, ["-"], {
    encoding: "utf8",
    stdio: "pipe",
    input: expression,
  });

  return [
    "cspell.settings =",
    `# ${directive("disable")}`,
    formatted.trimEnd(),
    `# ${directive("enable")}`,
    ";",
  ].join("\n");
}

// The overrides that list words. Others are not asked to take any.
function wordOverrides(library, settings, files, configPath) {
  return (settings.overrides ?? []).filter(takesWords).map((override) => {
    const globs = [override.filename].flat().map((glob) => glob.glob ?? glob);

    // asks cspell whether the override applies, by giving it a word to add
    const probe = {
      globRoot: settings.globRoot,
      overrides: [{ filename: override.filename, words: ["covered"] }],
    };
    const covers = files.filter((file) =>
      library
        .calcOverrideSettings(probe, path.resolve(file))
        .words?.includes("covered"),
    );

    return {
      words: listedWords(override),
      place: `the override for ${globs.join(", ")} in ${configPath}`,
      covers: new Set(covers),
    };
  });
}

function takesWords(override) {
  return Boolean(override.words || override.ignoreWords);
}

// The files that `cspell lint .` reads, and what it finds wrong in them.
async function lint(app, lintOptions) {
  const files = [];
  const misspelled = [];
  const errors = [];

  const result = await app.lint(
    ["."],
    { showSuggestions: true, ...lintOptions },
    {
      progress: (item) => {
        if (item.type === "ProgressFileComplete" && item.processed !== false) {
          files.push(path.relative(".", item.filename));
        }
      },
      issue: (issue) => {
        const file = path.relative(".", fileURLToPath(issue.uri));
        const suggestions = issue.suggestions?.length
          ? ` (${issue.suggestions.join(", ")})`
          : "";

        misspelled.push({
          word: issue.text,
          message: `${file}:${issue.row}:${issue.col}  ${issue.text}${suggestions}`,
        });
      },
      error: (message, error) => errors.push(`${message} ${error}`),
    },
  );

  if (result.errors > 0) {
    throw new Error(`cspell failed:\n${errors.join("\n")}`);
  }

  misspelled.sort((left, right) => left.message.localeCompare(right.message));

  return { files: files.sort(), misspelled };
}

async function findConfig(loader, from) {
  const file = await loader.searchForConfigFile(path.resolve(from));
  if (file === undefined) {
    return undefined;
  }

  const relative = path.relative(".", fileURLToPath(file.url));

  return relative.startsWith("..") ? undefined : { path: relative, file };
}

async function otherConfigs(loader, files, configPath) {
  const others = new Set();

  for (const file of files) {
    const found = await findConfig(loader, file);
    if (found !== undefined && found.path !== configPath) {
      others.add(found.path);
    }
  }

  return [...others].sort();
}

// The words that the comments of a file list, and the words that cspell would
// not know in it if neither the config nor a comment listed any.
async function checkWithoutLists(library, file, text, settings) {
  const empty = { words: [], userWords: [], ignoreWords: [] };

  const { settings: final } = await library.determineFinalDocumentSettings(
    { uri: pathToFileURL(path.resolve(file)).href, text },
    {
      ...settings,
      ...empty,
      overrides: settings.overrides?.map((override) => ({
        ...override,
        ...empty,
      })),
      // cspell stops reporting after a while, and every use has to be seen
      maxNumberOfProblems: Number.MAX_SAFE_INTEGER,
      maxDuplicateProblems: Number.MAX_SAFE_INTEGER,
    },
  );

  // the name cspell gives the words of comments, which is not public
  const fromComments = "[in-document-dict]";
  const comments = final.dictionaryDefinitions.find(
    (dictionary) => dictionary.name === fromComments,
  );

  // deprecated, but the replacements read the comments again
  const issues = await library.validateText(
    text,
    library.finalizeSettings({
      ...final,
      dictionaries: final.dictionaries.filter((name) => name !== fromComments),
      dictionaryDefinitions: final.dictionaryDefinitions.filter(
        (dictionary) => dictionary !== comments,
      ),
    }),
    { generateSuggestions: false },
  );

  return {
    // without the end of a block comment, like `-->`, which cspell also reads
    inComments: listedWords(comments).filter((word) => /\p{L}/u.test(word)),
    unknown: issues.map((issue) => ({
      word: issue.text,
      line: text.slice(0, issue.offset).split("\n").length,
    })),
  };
}

// This relies on how cspell works inside, and a change there would not throw.
// It would only make the advice wrong, so a made up file is checked first.
async function checkLibrary(library) {
  const made = ["qzcomment", "qzlisted", "qzoverridden"];

  const { inComments, unknown } = await checkWithoutLists(
    library,
    "probe.js",
    `// ${directive("ignore")} ${made[0]}\n${made.join(" ")}\n`,
    {
      words: [made[1]],
      overrides: [{ filename: "**", words: [made[2]] }],
    },
  );

  const found = unknown.map(({ word }) => word);
  if (
    inComments.join() !== made[0] ||
    !made.every((word) => found.includes(word))
  ) {
    throw new Error(
      "the cspell libraries no longer work the way this check expects",
    );
  }
}

function listedWords(settings) {
  return [...(settings?.words ?? []), ...(settings?.ignoreWords ?? [])];
}

// cspell does not care about case, and a listed word also covers its
// possessive, so words are keyed without either.
function keyOf(word) {
  return word.toLowerCase().replace(/['’]s$/, "");
}

function list(listed, word, place) {
  const key = keyOf(word);
  if (!listed.has(key)) {
    listed.set(key, { word, places: new Set() });
  }
  listed.get(key).places.add(place);
}

// Keeps the first line of every file that uses a word.
function use(used, word, file, line) {
  const key = keyOf(word);
  if (!used.has(key)) {
    used.set(key, new Map());
  }
  if (!used.get(key).has(file)) {
    used.get(key).set(file, line);
  }
}

function words(placements) {
  return placements
    .map((placement) => placement.word)
    .sort((left, right) => left.localeCompare(right))
    .join(" ");
}

// Joined, so that cspell does not read it as a comment of this file.
function directive(name) {
  return ["cspell", name].join(":");
}

function commentPlace(file) {
  return `a comment in ${file}`;
}

function section(title, lines) {
  return lines.length === 0
    ? []
    : [[title, ...lines.map((line) => `  ${line}`)].join("\n")];
}

function report(sections) {
  if (sections.length > 0) {
    console.error(sections.join("\n\n"));
    process.exitCode = 1;
  }
}

function load(cspell, module) {
  return import(pathToFileURL(path.join(cspell, module)).href);
}
