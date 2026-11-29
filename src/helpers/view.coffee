View =

  create: ( page, target ) ->
    view = { active: false, initialized: false, target }
    page.views.push view
    view

  find: ( page, target ) ->
    page.views.find ( view ) ->
      target == view.target

  get: ( page, target ) ->
    ( View.find page, target ) ? ( View.create page, target )

  selector: ( view ) ->
    escaped = ( view.target ? "" ).replace /['\\]/g, "\\$&"
    "[data-target='#{ escaped }']"


export default View