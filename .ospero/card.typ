#let reference-text(supplement, title) = {
  if supplement == auto or supplement == [] { title } else { supplement }
}

#let card-source(body) = {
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

#let include-note(body, .._options) = body
