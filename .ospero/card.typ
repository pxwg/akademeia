#let reference-text(supplement, title) = {
  if supplement == auto or supplement == [] { title } else { supplement }
}

#let card-source(body) = {
  show ref: it => context {
    let target = query(it.target).at(0, default: none)
    if target == none {
      reference-text(it.supplement, str(it.target))
    } else if target.func() == heading and target.numbering == none {
      link(it.target, reference-text(it.supplement, target.body))
    } else { it }
  }
  body
}

#let include-note(body, .._options) = body
