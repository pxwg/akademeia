open Ospero.Core
open Cards

let slice source start stop = String.sub source start (stop - start)
let blank = function ' ' | '\t' | '\r' -> true | _ -> false
let key = function 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' -> true | _ -> false
let label c = key c || c = ':' || c = '.'

let rec back test source i =
  if i > 0 && test source.[i - 1] then back test source (i - 1) else i

let rec forward test source stop i =
  if i < stop && test source.[i] then forward test source stop (i + 1) else i

let sub source start = slice source start (String.length source)
let quote s = "\"" ^ s ^ "\""

type item = {
  label : string;
  detail : string;
  filter : string;
  kind : int;
  start : int;
  stop : int;
  text : string;
  snippet : bool;
}

let item ?filter ?(snippet = false) ~detail ~kind label start stop text =
  {
    label;
    detail;
    filter = Option.value filter ~default:label;
    kind;
    start;
    stop;
    text;
    snippet;
  }

let metadata ~snippets ~source ~block ~at =
  let line_start =
    Option.fold ~none:0 ~some:succ (String.rindex_from_opt source (at - 1) '\n')
  in
  let line_end =
    Option.value (String.index_from_opt source at '\n') ~default:block.P.stop
  in
  let marker = forward blank source line_end line_start + 3 in
  if at < marker then []
  else
    let start = back key source at and stop = forward key source line_end at in
    let start = if start > marker && source.[start - 1] = '"' then start - 1 else start in
    let stop = if stop < line_end && source.[stop] = '"' then stop + 1 else stop in
    let normalize text =
      Str.global_replace (Str.regexp "^[ \t]*///") "" text
      |> Str.global_replace (Str.regexp "#[^\n]*") ""
    in
    let before = normalize (slice source block.start start) |> String.trim in
    let after = normalize ("///" ^ slice source stop block.stop) |> String.trim in
    let typed = slice source start at in
    let prefix = if String.starts_with ~prefix:"\"" typed then sub typed 1 else typed in
    let matches pattern text =
      Str.string_match (Str.regexp pattern) text 0
      && Str.match_end () = String.length text
    in
    let assignment = "tags[ \t]*=" in
    let array_slot =
      "tags[ \t]*=[ \t\r\n]*\\[[ \t\r\n]*\\(\"[a-z]+\"[ \t\r\n]*,[ \t\r\n]*\\)*"
    in
    let values as_array =
      tags
      |> List.filter_map (fun tag ->
          let quoted = quote tag in
          let present text =
            try
              ignore (Str.search_forward (Str.regexp_string quoted) text 0);
              true
            with Not_found -> false
          in
          if (not (String.starts_with ~prefix tag)) || present before || present after
          then None
          else
            Some
              (item ~kind:12 ~detail:"tags" tag start stop
                 (if as_array then "[" ^ quoted ^ "]" else quoted)))
    in
    let line_prefix = slice source marker start in
    if String.contains line_prefix '#' then []
    else if before = "" && String.starts_with ~prefix:typed "tags" then
      let has_assignment = String.starts_with ~prefix:"=" after in
      if
        List.exists
          (fun line -> Str.string_match (Str.regexp "[ \t]*tags[ \t]*=") line 0)
          (String.split_on_char '\n' after)
      then []
      else
        let snippet = snippets && not has_assignment in
        [
          item ~kind:10 ~detail:"array: physics, math" ~snippet "tags" start stop
            (if has_assignment then "tags"
             else if snippet then "tags = [$1]"
             else "tags = []");
        ]
    else if matches assignment before then
      if String.starts_with ~prefix:"[" after then [] else values true
    else if matches array_slot before && (after = "" || after.[0] = ']' || after.[0] = ',')
    then values false
    else []

let references ~file ~source ~at observation =
  let prefix_start = back label source at in
  let start = prefix_start + zk_prefix_length in
  if prefix_start = 0 || source.[prefix_start - 1] <> '@' || at < start
     || slice source prefix_start start <> zk_prefix then []
  else
    (* Probe an unfinished reference using the same scanner as a complete one. *)
    let probe = slice source 0 start ^ "x " ^ sub source start in
    let rec found (node : Typst.node P.located) =
      (match (node.value, node.span) with
        | Reference _, Some span -> span.start = prefix_start - 1
        | _ -> false)
      || List.exists found (Typst.children node.value)
    in
    if not (List.exists found (Typst.scan ~file probe).nodes) then []
    else
      let stop = forward label source (String.length source) at in
      Graph.vertices (O.graph observation)
      |> List.map (fun (vertex : _ Graph.note Graph.vertex) ->
          let id = name vertex.id and title = title vertex.note.title.text in
          item ~kind:18 ~detail:id ~filter:(title ^ " " ^ id) title start stop id)

let items ~snippets ~file ~source ~at ~outline observation =
  let outline = Lazy.force outline in
  match
    List.find_map
      (fun heading ->
        match heading.Ospero.Syntax.Lang.Card.metadata_span with
        | Some span when span.start <= at && at <= span.stop -> Some span
        | _ -> None)
      outline.Ospero.Syntax.Lang.Card.headings
  with
  | Some block -> metadata ~snippets ~source ~block ~at
  | None -> references ~file ~source ~at observation
