open Ospero.Core
open Cards
module Card = Syntax.Lang.Card

let kind = "refactor.rewrite.ospero.registerCard"

type edit = { id : string; marker : int option; label : int }

let propose ~at ~sources ~(outline : (_, _, _) Card.outline) definitions =
  let heading =
    outline.headings |> List.rev |> List.find_opt (fun head -> head.Card.start <= at)
  in
  Option.bind heading (fun (head : (Typst.heading, _) Card.heading) ->
      let title = head.identity.value.title in
      if head.identity.value.label <> None || String.trim title.value = "" then None
      else
        let parent =
          definitions
          |> List.fold_left
               (fun nearest (definition : _ O.definition) ->
                 match definition.note with
                 | Some span
                   when definition.rejected = [] && span.start <= head.start
                        && head.start < span.stop && span.start < head.start -> (
                     match nearest with
                     | Some (start, _) when start >= span.start -> nearest
                     | _ -> Some (span.start, definition.id.value))
                 | _ -> nearest)
               None
        in
        Option.map
          (fun (_, parent) ->
            let prefix = name parent ^ ":" in
            let pattern = Str.regexp (Str.quote ("<" ^ prefix) ^ "\\([1-9][0-9]*\\)>") in
            let occupied = Hashtbl.create 16 in
            Files.iter
              (fun _ text ->
                let rec collect start =
                  match Str.search_forward pattern text start with
                  | exception Not_found -> ()
                  | _ ->
                      let next = Str.match_end () in
                      Hashtbl.replace occupied (Str.matched_group 1 text) ();
                      collect next
                in
                collect 0)
              sources;
            let rec allocate index =
              let suffix = string_of_int index in
              if Hashtbl.mem occupied suffix then allocate (index + 1)
              else prefix ^ suffix
            in
            {
              id = allocate 1;
              marker = (if head.metadata_span = None then Some head.start else None);
              label = head.title.stop;
            })
          parent)
