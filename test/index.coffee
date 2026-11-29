import express from "express"
import esbuild from "esbuild"
import { test } from "@dashkite/amen"
import print from "@dashkite/amen-console"
import { pipe } from "@dashkite/joy/function"
import * as K from "@dashkite/katana"
import Mimic from "@dashkite/mimic"

import puritySuite from "./purity"

waitDefaults =
  timeout: 10000

allPassed = ( node ) ->
  if !node?
    false
  else
    result = node[ 1 ]
    if Array.isArray result
      result.every allPassed
    else
      result == true

buildClientBundle = ->
  built = await esbuild.build
    entryPoints: [ "build/browser/test/client/index.js" ]
    bundle: true
    write: false
    format: "esm"
    platform: "browser"
    conditions: [ "browser", "import", "default" ]
  built.outputFiles[ 0 ].text

htmlPage = """
  <!doctype html>
  <html>
    <head>
      <meta charset="utf-8">
      <script type="module" src="/test.js"></script>
    </head>
    <body></body>
  </html>
"""

createServer = ( script ) ->
  application = express()
  application.get "/", ( request, response ) ->
    response.type "html"
    response.send htmlPage
  application.get "/test.js", ( request, response ) ->
    response.type "application/javascript"
    response.send script
  application.get "/favicon.ico", ( request, response ) ->
    response.status 204
    response.end()
  new Promise ( resolve ) ->
    server = application.listen 0, -> resolve server

startBrowser = ( port ) ->
  run = pipe [
    Mimic.browser
    Mimic.context
    Mimic.page
    Mimic.console Mimic.report.console
    Mimic.error Mimic.report.error
    Mimic.goto "http://localhost:#{ port }/"
    Mimic.waitFor ( -> ( window.__test? ) || ( window.__testError? )),
      waitDefaults
    Mimic.evaluate ->
      results: window.__test
      error: window.__testError
  ]
  run()

finishBrowser = pipe [
  K.down
  Mimic.close
]

runBrowserTests = ->
  script = await buildClientBundle()
  server = await createServer script
  { port } = server.address()
  stack = null
  try
    stack = await startBrowser port
    [ rest..., payload ] = stack
    payload
  finally
    if stack?
      await finishBrowser stack
    server.close()

resolveBrowserSuite = ->
  try
    payload = await runBrowserTests()
    if payload?.error?
      await test "Krypton Browser Execution", ->
        throw new Error payload.error.message
    else if payload?.results?
      payload.results
    else
      await test "Krypton Browser Results", ->
        throw new Error "Missing browser test results"
  catch error
    await test "Krypton Browser Runner", -> throw error

do ->
  purityResults = await puritySuite()
  browserResults = await resolveBrowserSuite()
  combined = await test "Krypton", [ purityResults, browserResults ]
  print combined
  process.exit if ( allPassed combined ) then 0 else 1
