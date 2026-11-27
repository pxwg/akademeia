open Ospero.Core
open Cards
module Card = Syntax.Lang.Card

let kind = "refactor.rewrite.ospero.registerCard"

type edit = { id : string; marker : int option; label : int }

let propose ~file ~source ~at ~sources observation =
  let heading =
    (Typst.scan ~file source).headings |> List.rev
    |> List.find_opt (fun head -> head.Card.start <= at)
  in
  Option.bind heading (fun (head : (Typst.heading, _) Card.heading) ->
      let title = head.identity.value.title in
      if head.identity.value.label <> None || String.trim title.value = "" then None
      else
        let parent =
          O.all_definitions observation
          |> List.fold_left
               (fun nearest (definition : _ O.definition) ->
                 match definition.note with
                 | Some span
                   when definition.rejected = [] && contains file head.start span
                        && span.start < head.start -> (
                     match nearest with
                     | Some (start, _) when start >= span.start -> nearest
                     | _ -> Some (span.start, definition.id.value))
                 | _ -> nearest)
               None
        in
        Option.map
          (fun (_, parent) ->
            let rec allocate index =
              let id = name parent ^ ":" ^ string_of_int index in
              let label = Str.regexp_string ("<" ^ id ^ ">") in
              let taken =
                Files.exists
                  (fun _ text ->
                    try
                      ignore (Str.search_forward label text 0);
                      true
                    with Not_found -> false)
                  sources
              in
              if taken then allocate (index + 1) else id
            in
            {
              id = allocate 1;
              marker = (if head.metadata_span = None then Some head.start else None);
              label = head.title.stop;
            })
          parent)
