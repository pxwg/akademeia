#let registry = json(bytes(sys.inputs.at("akademeia-registry", default: "{}")))
#let reader = "akademeia-registry" in sys.inputs

#let reference-text(supplement, title) = {
  if supplement == auto or supplement == [] { title } else { supplement }
}

#let card-source(body) = {
  if reader { body } else {
    show ref: it => context {
      let key = str(it.target)
      if key.starts-with("zk:") {
        let id = key.slice(3)
        let destination = label(id)
        let target = query(destination).at(0, default: none)
        if target == none {
          reference-text(it.supplement, id)
        } else if target.func() == heading and target.numbering == none {
          link(destination, reference-text(it.supplement, target.body))
        } else {
          ref(destination, supplement: it.supplement)
        }
      } else { it }
    }
    body
  }
}

#let card-link(id, supplement) = {
  let entry = registry.at(id, default: (title: id))
  let body = reference-text(supplement, entry.title)
  if reader {
    let href = if id == "home" { "#" } else { "#stack=" + id }
    html.elem(
      "span",
      attrs: (class: "zk-link", "data-zk-target": id),
      html.elem("a", attrs: (href: href, "data-card": id), body),
    )
  } else { body }
}

#let card-links(body) = {
  show ref: it => {
    let key = str(it.target)
    if key.starts-with("zk:") { card-link(key.slice(3), it.supplement) } else { it }
  }
  body
}

#let title-refs(body) = {
  show ref: it => {
    let key = str(it.target)
    if key.starts-with("zk:") {
      let id = key.slice(3)
      let entry = registry.at(id, default: (title: id))
      reference-text(it.supplement, entry.title)
    } else { it }
  }
  body
}

#let include-note(body, ..options) = {
  if not reader { return body }
  let reference = if body.func() == ref { body } else { body.children.find(it => it.func() == ref) }
  if reference == none { return body }
  let key = str(reference.target)
  let id = if key.starts-with("zk:") { key.slice(3) } else { key }
  let supplement = reference.fields().at("supplement", default: auto)
  let title-opt = options.named().at("title", default: auto)
  let default-title = registry.at(id, default: (title: id)).title
  let summary = if title-opt != auto { title-opt } else { reference-text(supplement, default-title) }
  let href = if id == "home" { "#" } else { "#stack=" + id }
  html.elem(
    "section",
    attrs: (class: "block", "data-zk-node": id),
    html.elem(
      "details",
      attrs: ("data-embed": id, "data-zk-include": id, "data-zk-level": "2"),
      html.elem(
        "summary",
        html.elem(
          "header",
          html.elem("h2")[#title-refs(summary) #html.elem(
            "span",
            attrs: (class: "slug"),
            html.elem(
              "span",
              attrs: (class: "zk-link", "data-zk-source": id, "data-zk-target": id),
              html.elem("a", attrs: (href: href, "data-card": id), "[" + id + "]"),
            ),
          )],
        ),
      ),
    ),
  )
}

// HTML math & layout rules (migrated from zettypst/typst/site/lib.typ).
#let paged-only = (
  math.cancel,
  math.underline,
  underline,
  box,
  block,
  stack,
  grid,
  place,
  scale,
  move,
  rotate,
)

#let needs-frame(value) = if type(value) == array {
  value.any(needs-frame)
} else if type(value) == content {
  (
    value.func() in paged-only
      or repr(value.func()) == "frame"
      or value.fields().values().any(needs-frame)
  )
} else { false }

#let on-html(rule) = it => context if target() == "html" { rule(it) } else { it }

#let html-rules(body) = {
  set text(size: 12pt)
  show math.equation: on-html(it => {
    if not needs-frame(it.body) { return it }
    show underline: line => box(line)
    if it.block { html.div(class: "zk-frame", html.frame(it)) } else {
      box(html.frame(it))
    }
  })
  show math.overline: on-html(it => math.accent(it.body, "\u{203E}"))
  show box: on-html(it => {
    let inner = it.body
    if inner == none or repr(inner.func()) == "frame" or not needs-frame(inner) {
      return it
    }
    box(html.frame(it))
  })
  show selector.or(stack, grid, place, scale, move, rotate): on-html(
    it => html.div(class: "zk-frame", html.frame(it)),
  )
  show align: on-html(it => {
    let x = it.alignment.x
    let side = if x == center { "center" } else if x in (right, end) { "right" } else { "left" }
    html.div(style: "text-align: " + side, it.body)
  })
  body
}
