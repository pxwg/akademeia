open Ospero.Core
module Syntax = Ospero.Syntax
module Typst = Syntax.Lang.Typst
module P = Provenance
module O = Observation
module Files = Map.Make (String)
module Ids = Set.Make (Graph.Vertex_id)

let name = Graph.Vertex_id.to_string
let tags = [ "physics"; "math" ]

type metadata = { tags : string list option }

let schema =
  Schema.(
    record
      (let+ tags = option "tags" (list (choice (List.map (fun s -> (s, s)) tags))) in
       { tags }))

type relation = Reference | Inclusion

type action =
  | Define of Text.t P.located
  | Link of string P.located
  | Include of string P.located

let define =
  Syntax.Action.declare ~name:"define"
    Syntax.Args.(spec (required "contents" contents ~get:Fun.id))

let reference name =
  Syntax.Action.declare ~name Syntax.Args.(spec (required "target" string ~get:Fun.id))

let link = reference "link"
let include_note = reference "include"

let input =
  Syntax.Frontend_input.create ~metadata:schema
    [
      Syntax.Frontend_input.action define ~decode:(fun contents -> Ok (Define contents));
      Syntax.Frontend_input.action link ~decode:(fun target -> Ok (Link target));
      Syntax.Frontend_input.action include_note ~decode:(fun target ->
          Ok (Include target));
    ]

let zk_prefix = "zk:"
let zk_prefix_length = String.length zk_prefix

let missing_target ?span message =
  Syntax.Invalid [ Syntax.Lang.Card.invalid ?span message ]

let zk_target (target : string P.located) =
  if target.value = zk_prefix then
    missing_target ?span:target.span "Expected a card ID after zk:"
  else if String.starts_with ~prefix:zk_prefix target.value then
    let value =
      String.sub target.value zk_prefix_length
        (String.length target.value - zk_prefix_length)
    in
    let span =
      Option.map
        (fun (span : P.span) -> { span with start = span.start + zk_prefix_length })
        target.span
    in
    Syntax.Matched (P.located ?span value)
  else Syntax.No_match

let at_target (context : Typst.context) (target : string P.located) =
  match target.value, target.span with
  | "zk", Some span ->
      (* The Typst scanner treats a trailing colon as punctuation. *)
      let colon = { span with start = span.stop; stop = span.stop + 1 } in
      (match (context.slice colon).value.text with
       | ":" ->
           let span = { span with start = span.start - 1; stop = colon.stop } in
           missing_target ~span "Expected a card ID after @zk:"
       | _ | (exception Invalid_argument _) -> Syntax.No_match)
  | _ -> zk_target target

let config =
  let actions =
    Typst.actions
    |> Typst.Sugar.nested_card define (fun ~contents ~depth:_ -> contents)
    |> Syntax.Action_rules.bind ~sugar:"zk-reference" link (fun node context ->
        match node.P.value with
        | Typst.Reference { target; _ } -> at_target context target
        | Typst.Call
            { name = { value = "ref"; _ };
              arguments = [ { name = None; value = { value = Label value; span } } ];
              trailing = []; _ } ->
            let span = Option.map (fun (s : P.span) -> { s with start = s.start + 1; stop = s.stop - 1 }) span in
            zk_target (P.located ?span value)
        | _ -> Syntax.No_match)
    |> Syntax.Action_rules.bind ~sugar:"include-note" include_note (fun node context ->
        match node.P.value with
        | Typst.Call { name = { value = "include-note"; _ }; trailing; arguments; inner }
          when List.length trailing = 1
               || (match arguments with
                   | { name = None; value = { value = Contents _; _ } } :: _ -> true
                   | _ -> false) ->
            (match inner with
             | [ { value = Typst.Reference { target; _ }; _ } ] ->
                 at_target context target
             | _ -> Syntax.No_match)
            |> (function
                | Syntax.No_match ->
                    Syntax.Invalid
                      [ Syntax.Lang.Card.invalid ?span:node.span "include-note takes one @zk:id reference" ]
                | result -> result)
        | _ -> Syntax.No_match)
  in
  Syntax.configure [ Typst.adapter ~actions input ]

module Decode = Frontend.Decode (struct
  type nonrec metadata = metadata
  type nonrec action = action

  let decode_metadata = Syntax.Frontend_input.decode_metadata input
  let decode_action = Syntax.Frontend_input.decode_action input
end)

type consumption =
  | Link_ref of Graph.Vertex_id.t
  | Embed_card of Graph.Vertex_id.t
  | Nested_card of Graph.Vertex_id.t

let observe (project : Frontend.raw_project) =
  let module Driver = Frontend.Make (struct
    include Decode

    type nonrec relation = relation
    type nonrec consumption = consumption
    type error = Frontend.Diagnostic.t

    let relate relation (target : string P.located) =
      match Graph.Vertex_id.of_string target.value with
      | Ok id ->
          let emit =
            match relation with
            | Reference -> O.Emit (O.Observed.Consume (Link_ref id))
            | Inclusion -> O.Emit (O.Observed.Consume (Embed_card id))
          in
          [ O.Relate { relation; target = { target with value = id } }; emit ]
      | Error message -> [ O.Fail (Syntax.Lang.Card.invalid ?span:target.span message) ]

    let interpret = function
      | Link target -> relate Reference target
      | Include target -> relate Inclusion target
      | Define contents -> (
          match Syntax.parse_contents config contents with
          | Ok note ->
              let decoded = decode_source note in
              [
                O.Define decoded;
                O.Emit (O.Observed.Consume (Nested_card decoded.value.id.value));
              ]
          | Error errors -> List.map (fun diagnostic -> O.Fail diagnostic) errors)
  end) in
  Driver.observe project

let parse file native =
  Syntax.parse_project config [ { Syntax.file; language = Typst.language; native } ]

let is_source directory file =
  String.starts_with ~prefix:(directory ^ "/") file
  && Filename.check_suffix file ".typ"
  && not
       (List.exists
          (fun part -> part = "." || part = ".." || part = "")
          (String.split_on_char '/'
             (String.sub file
                (String.length directory + 1)
                (String.length file - String.length directory - 1))))

let disk_sources directory =
  let rec walk files path =
    match (Unix.lstat path).st_kind with
    | Unix.S_DIR ->
        Array.fold_left
          (fun files entry -> walk files (Filename.concat path entry))
          files (Sys.readdir path)
    | Unix.S_REG when Filename.check_suffix path ".typ" ->
        Files.add path (In_channel.with_open_bin path In_channel.input_all) files
    | _ -> files
    | exception Unix.Unix_error (Unix.ENOENT, _, _) -> files
  in
  walk Files.empty directory

let definition observation id =
  O.definitions observation id
  |> List.find_opt (fun (decl : _ O.definition) -> decl.rejected = [])

let contains file at (span : P.span) =
  span.file = file && span.start <= at && at < span.stop

let at_span file at = Option.fold ~none:false ~some:(contains file at)

let target_at references definitions file at =
  match List.find_opt (fun (r : _ O.reference) -> at_span file at r.call) references with
  | Some r -> Some r.target.value
  | None ->
      definitions
      |> List.find_map (fun (d : _ O.definition) ->
          if at_span file at d.id.span then Some d.id.value else None)

let title source =
  if String.starts_with ~prefix:"#text(" source && String.ends_with ~suffix:")" source
  then
    match Yojson.Safe.from_string (String.sub source 6 (String.length source - 7)) with
    | `String title -> title
    | _ | (exception Yojson.Json_error _) -> source
  else source

let diagnostic_text (d : Frontend.Diagnostic.t) =
  match d.problem with
  | Invalid message -> message
  | Missing_identity _ -> "Add a trailing <id> to declare this card"
  | Unknown_field { name; _ } -> "Unknown metadata field: " ^ name
  | Duplicate_field name -> "Duplicate metadata field: " ^ name
  | Invalid_choice { given; choices } ->
      given ^ " must be one of " ^ String.concat ", " choices
  | Type_mismatch _ -> "Expected tags to be an array of strings"
  | _ -> "Invalid card declaration"

let problems observation diagnostics =
  let unpack fallback (d : Frontend.Diagnostic.t) =
    ((match d.span with Some _ -> d.span | None -> fallback), diagnostic_text d)
  in
  List.map (unpack None) diagnostics
  @ List.concat_map
      (fun (issue : _ P.located) ->
        match issue.value with
        | O.Metadata_error (_, Frontend.Metadata_decode errors)
        | O.Action_error
            (_, Frontend.Action_decode (Unread errors | Undecoded (_, errors))) ->
            List.map (unpack issue.span) errors
        | O.Action_error (_, Frontend.Interpretation error) -> [ unpack issue.span error ]
        | O.Duplicate_definition id -> [ (issue.span, "Duplicate card: " ^ name id) ]
        | O.Reference_error { problem = Graph.Missing_endpoint (_, _, id); _ } ->
            [ (issue.span, "Unresolved card: " ^ name id) ]
        | _ -> [])
      (O.issues observation)
