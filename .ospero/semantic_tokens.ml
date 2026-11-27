open Ospero.Core
open Cards
module Card = Syntax.Lang.Card
module Value = Syntax.Lang.Value

type kind = Marker | Key | String | Heading | Identity

let legend =
  [
    (Marker, "keyword");
    (Key, "property");
    (String, "string");
    (Heading, "type");
    (Identity, "enumMember");
  ]

let indices = List.mapi (fun index (kind, _) -> (kind, index)) legend

let data ~file ~source observation =
  let spans = ref [] in
  let add kind start stop =
    if start < stop then spans := (start, stop, List.assoc kind indices) :: !spans
  in
  let located kind =
    Option.iter (fun (s : P.span) -> if s.file = file then add kind s.start s.stop)
  in
  let marker start stop =
    let start = Completion.forward Completion.blank source stop start in
    add Marker start (min stop (start + 3))
  in
  let rec metadata_markers start stop =
    marker start stop;
    match String.index_from_opt source start '\n' with
    | Some newline when newline + 1 < stop -> metadata_markers (newline + 1) stop
    | _ -> ()
  in
  let outline = Typst.scan ~file source in
  List.iter
    (fun heading ->
      match heading.Card.metadata_span with
      | None -> ()
      | Some block -> (
          metadata_markers block.start block.stop;
          let h : Typst.heading = heading.identity.value in
          located Heading h.title.span;
          Option.iter
            (fun (label : string P.located) -> located Identity label.span)
            h.label;
          match h.metadata with
          | Some (Ok fields) ->
              List.iter
                (fun ((key, value) : Value.field) ->
                  located Key key.span;
                  match value.value with
                  | Array values ->
                      List.iter
                        (fun (value : Value.t P.located) ->
                          match value.value with
                          | String _ -> located String value.span
                          | _ -> ())
                        values
                  | _ -> ())
                fields
          | _ -> ()))
    outline.headings;
  List.iter
    (fun start ->
      let stop =
        Option.value
          (String.index_from_opt source start '\n')
          ~default:(String.length source)
      in
      let first = Completion.forward Completion.blank source stop start in
      marker first stop;
      let keyword = Completion.forward Completion.blank source stop (first + 3) in
      add Marker keyword (min stop (keyword + 3)))
    outline.closes;
  List.iter
    (fun (r : _ O.reference) -> located Identity r.target.span)
    (O.references observation);
  (* LSP encodes single-line tokens as line and column deltas in negotiated units. *)
  let rec encode line line_start last_line last_column last_stop acc = function
    | [] -> List.rev acc
    | (start, stop, kind) :: remaining as spans -> (
        match String.index_from_opt source line_start '\n' with
        | Some newline when start >= newline ->
            encode (line + 1) (newline + 1) last_line last_column last_stop acc spans
        | newline ->
            let line_stop = Option.value newline ~default:(String.length source) in
            let line_stop =
              if line_stop > line_start && source.[line_stop - 1] = '\r' then
                line_stop - 1
              else line_stop
            in
            let ending = min stop line_stop in
            if start >= ending || start < last_stop then
              encode line line_start last_line last_column last_stop acc remaining
            else
              let column = start - line_start in
              let delta = if line = last_line then column - last_column else column in
              let acc =
                0 :: kind :: (ending - start) :: delta :: (line - last_line) :: acc
              in
              encode line line_start line column ending acc remaining)
  in
  encode 0 0 0 0 0 [] (List.sort_uniq compare !spans)
