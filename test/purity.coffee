import fs from "node:fs/promises"
import path from "node:path"
import assert from "@dashkite/assert"
import { test } from "@dashkite/amen"

collectJsFiles = ( directory ) ->
  results = []
  entries = await fs.readdir directory, withFileTypes: true
  for entry in entries
    fullPath = path.join directory, entry.name
    if entry.isDirectory()
      nested = await collectJsFiles fullPath
      results.push nested...
    else if entry.name.endsWith ".js"
      results.push fullPath
  results

pathExists = ( candidate ) ->
  try
    await fs.access candidate
    true
  catch
    false

resolveRelativeImport = ( filePath, specifier ) ->
  base = path.resolve ( path.dirname filePath ), specifier
  if await pathExists base
    true
  else if await pathExists "#{ base }.js"
    true
  else
    await pathExists ( path.join base, "index.js" )

assertCleanContent = ( filePath, content ) ->
  assert !( /(?:from|import)\s*["']node:/.test content ),
    "Found node: import in #{ filePath }"
  assert !( /\brequire\s*\(/.test content ),
    "Found require() in #{ filePath }"
  assert !( /\bmodule\.exports\b/.test content ),
    "Found module.exports in #{ filePath }"
  assert !( /\bBuffer\b/.test content ),
    "Found Buffer reference in #{ filePath }"
  assert !( /@dashkite\/cordoba/.test content ),
    "Found @dashkite/cordoba reference in #{ filePath }"

assertCleanImports = ( filePath, content ) ->
  importPattern = /(?:from|import)\s*["'](\.[^"']+)["']/g
  for match from content.matchAll importPattern
    specifier = match[ 1 ]
    exists = await resolveRelativeImport filePath, specifier
    assert exists, "Dangling relative import '#{ specifier }' in #{ filePath }"
  return

assertCleanBrowserFile = ( filePath ) ->
  content = await fs.readFile filePath, "utf8"
  assertCleanContent filePath, content
  await assertCleanImports filePath, content

export default ->
  test "Browser ESM Import Map & Artifact Purity", [

    test "Atlas resolves browser ESM import map without @dashkite/cordoba", ->
      origin = process.env.ATLAS_URL
      assert origin?, "Expected ATLAS_URL from genie-atlas test hook"
      res = await fetch "#{origin}/import-map.json"
      assert.equal res.status, 200
      importMap = await res.json()
      keys = Object.keys ( importMap?.imports ? {})
      assert ( keys.length > 0 ), "Expected non-empty Atlas browser import map"
      serialized = JSON.stringify importMap
      assert !( /@dashkite\/cordoba/.test serialized ),
        "Found @dashkite/cordoba in resolved browser import map"

    test "build/browser/src/**/*.js is browser-clean with no dangling refs", ->
      rootDir = path.resolve "./build/browser/src"
      files = await collectJsFiles rootDir
      assert ( files.length >= 3 ), "Expected compiled browser src files"
      for filePath in files
        await assertCleanBrowserFile filePath
      return

  ]
