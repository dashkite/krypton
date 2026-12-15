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

resolveRunnerUrl = ->
  origin = process.env.ATLAS_URL
  if !origin?
    throw new Error "ATLAS_URL is required (run tests via genie test)"
  "#{origin}/__runner?entry=/test/client/index.js"

startBrowser = ( runnerUrl ) ->
  run = pipe [
    Mimic.browser
    Mimic.context
    Mimic.page
    Mimic.console Mimic.report.console
    Mimic.error Mimic.report.error
    Mimic.goto runnerUrl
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
  runnerUrl = resolveRunnerUrl()
  stack = null
  try
    stack = await startBrowser runnerUrl
    [ _rest..., payload ] = stack
    payload
  finally
    if stack?
      await finishBrowser stack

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
