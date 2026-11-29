import assert from "@dashkite/assert"
import { test } from "@dashkite/amen"
import * as Fn from "@dashkite/joy/function"
import Kr, { Krypton, Page, View } from "../../src/index"

class ShadowWidget extends HTMLElement

  connectedCallback: ->
    if !@shadowRoot?
      shadow = @attachShadow mode: "open"
      button = document.createElement "button"
      button.type = "button"
      button.textContent = "Emit"
      shadow.appendChild button

if !( customElements.get "kr-shadow-widget" )?
  customElements.define "kr-shadow-widget", ShadowWidget

makeShell = ( view, bodyHtml ) ->
  """
  <main>
    <section class="page" data-name="posts">
      <div class="view" data-target="#{ view.target }">
        #{ bodyHtml }
      </div>
    </section>
    <section class="page" data-name="other">
      <div class="view" data-target="/other">
        <button class="other-trigger">Other</button>
      </div>
    </section>
  </main>
  """

makeRouteContext = ({ name, pathname, search, extra... }) ->
  {
    data: { name }
    url: { pathname, search }
    bindings: { slug: "hello-world" }
    extra...
  }

dispatchFrom = ( target, eventName, detail ) ->
  event = new CustomEvent eventName,
    bubbles: true
    composed: true
    detail: detail
  target.dispatchEvent event

exportsSuite = ->
  test "exports default Krypton and named Krypton, Page, View", ->
    assert.equal Kr, Krypton
    assert Page?
    assert View?
    assert ( typeof Kr.page ) == "function"
    assert ( typeof Kr.show ) == "function"
    assert ( typeof Kr.event ) == "function"

pageHelperSuite = ->
  test "Page Helper", [

    test "Page.get, Page.find, and Page.list manage pages", ->
      page = Page.get "articles"
      assert.equal page.name, "articles"
      assert.equal page.active, false
      assert ( Array.isArray page.views )
      assert.equal ( Page.find "articles" ), page
      assert.equal ( Page.get "articles" ), page
      assert ( page in Page.list )
      assert !( Page.find "nonexistent-page" )?

    test "Page.remove removes view via Arr.remove and returns page", ->
      page = Page.get "cleanup-page"
      first = View.get page, "/cleanup/one"
      second = View.get page, "/cleanup/two"
      assert.equal page.views.length, 2
      returned = Page.remove page, first
      assert.equal returned, page
      assert.equal page.views.length, 1
      assert.equal page.views[ 0 ], second
      Page.remove page, first
      assert.equal page.views.length, 1

  ]

viewHelperSuite = ->
  test "View Helper", [

    test "View.get, View.find, and View.selector manage views", ->
      page = Page.get "authors"
      view = View.get page, "/authors?sort=asc"
      assert.equal view.target, "/authors?sort=asc"
      assert.equal view.active, false
      assert.equal view.initialized, false
      assert.equal ( View.find page, "/authors?sort=asc" ), view
      assert.equal ( View.get page, "/authors?sort=asc" ), view
      selector = View.selector view
      assert.equal selector, "[data-target='/authors?sort=asc']"
      assert !( View.find page, "/authors/missing" )?

    test "View.selector escapes single quotes and backslashes", ->
      page = Page.get "quoted-views"
      view = View.get page, "/posts?q=o'reilly\\guide"
      selector = View.selector view
      assert.equal selector, "[data-target='/posts?q=o\\'reilly\\\\guide']"

  ]

pageContextSuite = ->
  test "Kr.page Context Enrichment", [

    test "enriches context and distinguishes query targets", ->
      render = ( context ) -> makeShell context.view, "<p>Post</p>"
      prepare = Kr.page render
      firstInput = makeRouteContext
        name: "posts"
        pathname: "/posts"
        search: "?tag=news"
        locale: "en"
      first = prepare firstInput
      assert.equal first.name, "posts"
      assert.equal first.target, "/posts?tag=news"
      assert.equal first.locale, "en"
      assert.equal first.bindings.slug, "hello-world"
      assert.equal first.render, render
      assert.equal first.pages, Page.list
      assert.equal first.page, ( Page.find "posts" )
      assert.equal first.view, ( View.find first.page, "/posts?tag=news" )

      secondInput = makeRouteContext
        name: "posts"
        pathname: "/posts"
        search: "?tag=tech"
      second = prepare secondInput
      assert.equal second.page, first.page
      assert.notEqual second.view, first.view

  ]

showSuite = ->
  test "Kr.show Light-DOM Reconciliation", [

    test "renders view, captures view.html, and preserves live nodes", ->
      render = ({ view, heading }) ->
        makeShell view, "<h1>#{ heading }</h1><span id='live'>ok</span>"
      pipeline = Fn.pipe [
        Kr.page render
        Kr.show
      ]
      initialInput = makeRouteContext
        name: "posts"
        pathname: "/show-test"
        search: ""
        heading: "First"
      initial = pipeline initialInput
      assert.equal initial.view.initialized, true
      assert ( initial.view.html.includes "First" )
      liveSpan = document.querySelector "#live"
      assert liveSpan?
      liveSpan.preservedMarker = "kept"

      updatedInput = makeRouteContext
        name: "posts"
        pathname: "/show-test"
        search: ""
        heading: "Second"
      updated = pipeline updatedInput
      assert.equal updated.view, initial.view
      afterSpan = document.querySelector "#live"
      assert.equal afterSpan, liveSpan
      assert.equal afterSpan.preservedMarker, "kept"
      assert ( updated.view.html.includes "Second" )

  ]

verifyEventScoping = ->
  seen = []
  render = ({ view }) ->
    content = """
      <button class="light-trigger">Save</button>
      <kr-shadow-widget></kr-shadow-widget>
    """
    makeShell view, content
  pipeline = Fn.pipe [
    Kr.page render
    Kr.success ( event ) -> seen.push [ "success", event.detail ]
    Kr.failure ( event ) -> seen.push [ "failure", event.detail ]
    Kr.event "cancel", ( event ) -> seen.push [ "cancel", event.detail ]
    Kr.show
  ]
  routeContext = makeRouteContext
    name: "posts"
    pathname: "/events-test"
    search: "?step=1"
  context = pipeline routeContext
  viewElement = document.querySelector ( View.selector context.view )
  lightTrigger = viewElement.querySelector ".light-trigger"
  shadowButton = ( viewElement.querySelector "kr-shadow-widget" )
    .shadowRoot
    .querySelector "button"
  otherTrigger = document.querySelector ".other-trigger"

  dispatchFrom lightTrigger, "success", { id: 1 }
  dispatchFrom shadowButton, "failure", { reason: "shadow" }
  dispatchFrom lightTrigger, "cancel", { source: "light" }
  dispatchFrom otherTrigger, "success", { id: 99 }
  dispatchFrom document.body, "failure", { reason: "outside" }

  assert.equal seen.length, 3
  assert.deepEqual seen[ 0 ], [ "success", { id: 1 }]
  assert.deepEqual seen[ 1 ], [ "failure", { reason: "shadow" }]
  assert.deepEqual seen[ 2 ], [ "cancel", { source: "light" }]

  pipeline routeContext
  dispatchFrom lightTrigger, "success", { id: 2 }
  assert.equal seen.length, 4
  assert.deepEqual seen[ 3 ], [ "success", { id: 2 }]

verifyQuotedTarget = ->
  seen = []
  render = ({ view }) ->
    makeShell view, "<button class='quoted-trigger'>Trigger</button>"
  pipeline = Fn.pipe [
    Kr.page render
    Kr.success ( event ) -> seen.push event.detail
    Kr.event "custom", ( event ) -> seen.push event.detail
    Kr.show
  ]
  routeContext = makeRouteContext
    name: "posts"
    pathname: "/posts"
    search: "?q=o'reilly"
  context = pipeline routeContext
  selector = View.selector context.view
  assert.equal selector, "[data-target='/posts?q=o\\'reilly']"
  matches = document.querySelectorAll selector
  assert.equal matches.length, 1
  assert.equal context.view.initialized, true
  assert ( context.view.html.includes "quoted-trigger" )
  trigger = matches[ 0 ].querySelector ".quoted-trigger"
  otherTrigger = document.querySelector ".other-trigger"
  dispatchFrom trigger, "success", { ok: true }
  dispatchFrom trigger, "custom", { kind: "quoted" }
  dispatchFrom otherTrigger, "success", { ok: false }
  assert.deepEqual seen, [{ ok: true }, { kind: "quoted" }]

eventsSuite = ->
  test "Kr.event, Kr.success, and Kr.failure Scoping", [
    test "scopes to View.selector across Light/Shadow DOM once", ->
      verifyEventScoping()
    test "handles single quotes in view.target across DOM and events", ->
      verifyQuotedTarget()
  ]

do ->
  try
    window.__test = await test "Krypton Browser", [
      exportsSuite()
      pageHelperSuite()
      viewHelperSuite()
      pageContextSuite()
      showSuite()
      eventsSuite()
    ]
  catch error
    window.__testError =
      message: error?.message ? String error
      stack: error?.stack
