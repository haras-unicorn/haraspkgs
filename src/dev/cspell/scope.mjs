// cspell:ignore qzcomment qzlisted qzoverridden

// JavaScript and not Nushell, because only the libraries of cspell read files,
// configs and comments exactly the way cspell does.

import { readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

await main(JSON.parse(process.argv[2]));

// Checks that every word cspell was told about is listed in the narrowest
// place that covers all of its uses: a comment, an override or the config.
async function main({ cspell, lintOptions, ...rules }) {
  const app = await load(cspell, "cspell/dist/esm/index.js");
  const library = await load(cspell, "cspell-lib/dist/index.js");

  await checkLibrary(library);

  const files = await checkedFiles(app, lintOptions);
  const loader = library.createConfigLoader();
  const config = await findConfig(loader, ".");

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
      add(listed, word, commentPlace(file));
    }
    for (const word of unknown) {
      add(used, word, file);
    }
  }

  const overrides = wordOverrides(library, settings, files, configPath);
  for (const { words, place } of overrides) {
    for (const word of words) {
      add(listed, word, place);
    }
  }
  for (const word of listedWords(config?.file.settings)) {
    add(listed, word, configPath);
  }
  // cspell reads its config too, and listing a word is not using it
  for (const key of listed.keys()) {
    used.get(key)?.values.delete(configPath);
  }

  report(
    misplacedWords(listed, used, { ...rules, overrides, config: configPath }),
  );
}

function misplacedWords(listed, used, rules) {
  const problems = [];

  for (const [key, { word, values }] of listed) {
    // patterns and forbidden words, which are not words to place
    if (/[*!~+]/.test(word)) {
      continue;
    }

    const places = [...values].sort();
    const files = [...(used.get(key)?.values ?? [])].sort();
    const expected = expectedPlaces(files, rules);

    if (places.join() !== expected.join()) {
      const belongs =
        expected.length === 0
          ? "belongs nowhere, remove it"
          : `belongs in ${expected.join(", ")}`;

      problems.push(`${word}: listed in ${places.join(", ")}; ${belongs}`);
    }
  }

  return problems.sort();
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

// The overrides that list words. Others are not asked to take any.
function wordOverrides(library, settings, files, configPath) {
  return (settings.overrides ?? [])
    .filter((override) => override.words || override.ignoreWords)
    .map((override) => {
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

// The files that `cspell lint .` reads.
async function checkedFiles(app, lintOptions) {
  const files = [];
  const errors = [];

  const result = await app.lint(["."], lintOptions, {
    progress: (item) => {
      if (item.type === "ProgressFileComplete" && item.processed !== false) {
        files.push(path.relative(".", item.filename));
      }
    },
    error: (message, error) => errors.push(`${message} ${error}`),
  });

  if (result.errors > 0) {
    throw new Error(`cspell failed:\n${errors.join("\n")}`);
  }

  return files.sort();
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
    inComments: listedWords(comments),
    unknown: issues.map((issue) => issue.text),
  };
}

// This relies on how cspell works inside, and a change there would not throw.
// It would only make the advice wrong, so a made up file is checked first.
async function checkLibrary(library) {
  // joined, so that it is not read as a comment of this file
  const comment = ["cspell", "ignore"].join(":");
  const words = ["qzcomment", "qzlisted", "qzoverridden"];

  const { inComments, unknown } = await checkWithoutLists(
    library,
    "probe.js",
    `// ${comment} ${words[0]}\n${words.join(" ")}\n`,
    {
      words: [words[1]],
      overrides: [{ filename: "**", words: [words[2]] }],
    },
  );

  if (
    inComments.join() !== words[0] ||
    !words.every((word) => unknown.includes(word))
  ) {
    throw new Error(
      "the cspell libraries no longer work the way this check expects",
    );
  }
}

function listedWords(settings) {
  return [...(settings?.words ?? []), ...(settings?.ignoreWords ?? [])];
}

// cspell does not care about case, so the words are keyed without it.
function add(map, word, value) {
  const key = word.toLowerCase();
  if (!map.has(key)) {
    map.set(key, { word, values: new Set() });
  }
  map.get(key).values.add(value);
}

function commentPlace(file) {
  return `a comment in ${file}`;
}

function report(problems) {
  if (problems.length > 0) {
    console.error(problems.join("\n"));
    process.exitCode = 1;
  }
}

function load(cspell, module) {
  return import(pathToFileURL(path.join(cspell, module)).href);
}
