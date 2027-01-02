// JavaScript and not Nushell, because only the libraries of cspell read files,
// configs and comments exactly the way cspell does.

import { readFile } from "node:fs/promises";
import path from "node:path";
import { pathToFileURL } from "node:url";

await main(JSON.parse(process.argv[2]));

// Checks that every word cspell was told about is listed in the narrowest
// place that covers all of its uses.
async function main({ cspell, lintOptions, ...rules }) {
  const app = await load(cspell, "cspell/dist/esm/index.js");
  const library = await load(cspell, "cspell-lib/dist/index.js");

  const files = await checkedFiles(app, lintOptions);
  const root = await nearestConfig(library, ".");

  const listed = new Map();
  const used = new Map();
  const nearest = new Map();

  for (const file of files) {
    const config = await nearestConfig(library, file);
    nearest.set(file, config?.path);

    const { inComments, unknown } = await checkWithoutLists(library, file, [
      root?.settings,
      config?.settings,
    ]);
    for (const word of inComments) {
      add(listed, word, commentPlace(file));
    }
    for (const word of unknown) {
      add(used, word, file);
    }
  }

  const configs = new Set([root?.path, ...nearest.values()]);
  configs.delete(undefined);
  for (const config of configs) {
    const { settings } = await library.readConfigFile(path.resolve(config));
    for (const word of listedWords(settings)) {
      add(listed, word, config);
      // cspell reads its configs too, and listing a word is not using it
      used.get(word.toLowerCase())?.values.delete(config);
    }
  }

  const problems = misplacedWords(listed, used, {
    ...rules,
    nearest,
    root: root?.path ?? "cspell.yaml",
  });

  if (problems.length > 0) {
    console.error(problems.join("\n"));
    process.exitCode = 1;
  }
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
  { sharedFiles, filesWithoutComments, nearest, root },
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

  // cspell gives a file the words of its nearest config and of the root one,
  // so a list in between does not reach it
  const lists = [...new Set(files.map((file) => nearest.get(file)))];

  return [(lists.length === 1 && lists[0]) || root];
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

async function nearestConfig(library, file) {
  const settings = await library.searchForConfig(path.resolve(file));
  const filename = settings?.__importRef?.filename;
  if (filename === undefined) {
    return undefined;
  }

  const relative = path.relative(".", filename);

  return relative.startsWith("..") ? undefined : { path: relative, settings };
}

// The words that the comments of a file list, and the words that cspell would
// not know in it if no config and no comment listed any.
async function checkWithoutLists(library, file, configs) {
  const text = await readFile(file, "utf8");
  const merged = library.mergeSettings({}, ...configs.filter(Boolean));

  const { settings } = await library.determineFinalDocumentSettings(
    { uri: pathToFileURL(path.resolve(file)).href, text },
    {
      ...merged,
      words: [],
      userWords: [],
      ignoreWords: [],
      // cspell stops reporting after a while, and every use has to be seen
      maxNumberOfProblems: Number.MAX_SAFE_INTEGER,
      maxDuplicateProblems: Number.MAX_SAFE_INTEGER,
    },
  );

  // where cspell keeps the words of comments
  const fromComments = "[in-document-dict]";
  const comments = settings.dictionaryDefinitions.find(
    (dictionary) => dictionary.name === fromComments,
  );

  const issues = await library.validateText(
    text,
    library.finalizeSettings({
      ...settings,
      dictionaries: settings.dictionaries.filter(
        (name) => name !== fromComments,
      ),
      dictionaryDefinitions: settings.dictionaryDefinitions.filter(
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

function load(cspell, module) {
  return import(pathToFileURL(path.join(cspell, module)).href);
}
