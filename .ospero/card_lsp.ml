open Ospero.Core
open Cards
open Yojson.Safe.Util

let member key = function `Null -> `Null | json -> Yojson.Safe.Util.member key json
let obj fields = `Assoc fields
let str text = `String text
let list items = `List items
let int n = `Int n
let bool b = `Bool b
let uri file = Uri.make ~scheme:"file" ~host:"" ~path:file () |> Uri.to_string

let file_of json =
  let uri = json |> to_string |> Uri.of_string in
  if Uri.scheme uri <> Some "file" then invalid_arg "Expected a file URI";
  Uri.path uri |> Uri.pct_decode

let send fields =
  let body = Yojson.Safe.to_string (obj (("jsonrpc", str "2.0") :: fields)) in
  Printf.printf "Content-Length: %d\r\n\r\n%s%!" (String.length body) body

let receive () =
  let rec headers length =
    let line = String.trim (input_line stdin) in
    if line = "" then length
    else
      match String.index_opt line ':' with
      | Some colon
        when String.lowercase_ascii (String.sub line 0 colon) = "content-length" ->
          headers (int_of_string (String.trim (Completion.sub line (colon + 1))))
      | _ -> headers length
  in
  Yojson.Safe.from_string (really_input_string stdin (headers 0))

let position line character = obj [ ("line", int line); ("character", int character) ]

let line_starts source =
  let rec collect from starts =
    match String.index_from_opt source from '\n' with
    | Some ending -> collect (ending + 1) ((ending + 1) :: starts)
    | None -> Array.of_list (List.rev starts)
  in
  collect 0 [ 0 ]

let point starts offset =
  let rec search lo hi =
    if hi - lo = 1 then position lo (offset - starts.(lo))
    else
      let mid = (lo + hi) / 2 in
      if starts.(mid) <= offset then search mid hi else search lo mid
  in
  search 0 (Array.length starts)

let offset source starts json =
  let line = to_int (member "line" json) and column = to_int (member "character" json) in
  if line < 0 || line >= Array.length starts || column < 0 then None
  else
    let ending =
      if line + 1 < Array.length starts then starts.(line + 1) - 1
      else String.length source
    in
    if column <= ending - starts.(line) then Some (starts.(line) + column) else None

let range starts start stop =
  obj [ ("start", point starts start); ("end", point starts stop) ]

let location lines (span : P.span) =
  Files.find_opt span.file lines
  |> Option.map (fun starts ->
      obj
        [
          ("uri", str (uri span.file));
          ("range", range (Lazy.force starts) span.start span.stop);
        ])

let location_of lines observation id =
  Option.bind (definition observation id) (fun d ->
      Option.bind d.id.span (location lines))

let group_by_file span items =
  List.fold_left
    (fun files item ->
      match span item with
      | None -> files
      | Some (span : P.span) ->
          Files.update span.file
            (fun old -> Some (item :: Option.value ~default:[] old))
            files)
    Files.empty (List.rev items)

(* The Lit renderer validates each span against the current buffer text. *)
let reference_titles graph references source =
  references
  |> List.filter_map (fun (reference : _ O.reference) ->
      match (reference.edges, reference.call, reference.target.span) with
      | [ { Graph.relation = Reference; _ } ], Some span, Some target ->
          Graph.find_vertex graph reference.target.value
          |> Option.map (fun (vertex : _ Graph.note Graph.vertex) ->
              let label = title vertex.note.title.text in
              let supplement_start = target.stop + 1 in
              let label =
                if
                  source.[span.start] = '@'
                  && supplement_start < span.stop - 1
                  && source.[target.stop] = '['
                then Completion.slice source supplement_start (span.stop - 1)
                else label
              in
              (span.start, span.stop, Completion.slice source span.start span.stop, label))
      | _ -> None)

let observe_batches batches =
  let projects, diagnostics = List.split batches in
  let observation =
    observe
      {
        O.identities = List.concat_map (fun p -> p.O.identities) projects;
        notes = List.concat_map (fun p -> p.O.notes) projects;
      }
  in
  (observation, List.concat diagnostics)

type observation =
  (metadata Frontend.decoded, relation, consumption, Frontend.Diagnostic.t Frontend.failure) O.t

type snapshot = {
  sources : string Files.t;
  observation : observation;
  parsed : (Frontend.raw_project * Frontend.Diagnostic.t list) Files.t;
  diagnostics : Frontend.Diagnostic.t list;
  effective : (Graph.Vertex_id.t -> metadata Frontend.decoded Graph.note option) Lazy.t;
  lines : int array Lazy.t Files.t;
  references :
    (relation, Frontend.Diagnostic.t Frontend.failure) O.reference list Files.t;
  definitions : Frontend.Diagnostic.t Frontend.failure O.definition list Files.t;
  outlines :
    (Typst.heading, Typst.value, Typst.node) Syntax.Lang.Card.outline Lazy.t Files.t;
  tokens : int list Lazy.t Files.t;
}

let entries file index = Option.value ~default:[] (Files.find_opt file index)

let serve root =
  let directory = Filename.concat root "notes" in
  let buffers = ref Files.empty and disk = ref Files.empty in
  let snippets = ref false in
  let snapshot = ref None in
  let refresh ?(reload = false) () =
    if reload then disk := disk_sources directory;
    let open_text = Files.map fst !buffers in
    let sources = Files.union (fun _ _ buffer -> Some buffer) !disk open_text in
    match !snapshot with
    | Some ready when Files.equal String.equal ready.sources sources -> ready
    | _ ->
        let parsed = Files.mapi parse sources in
        let batches = List.map snd (Files.bindings parsed) in
        let observation, diagnostics = observe_batches batches in
        let effective = lazy (Card_policy.notes observation) in
        let lines = Files.map (fun source -> lazy (line_starts source)) sources in
        let references =
          group_by_file (fun (r : _ O.reference) -> r.call) (O.references observation)
        in
        let definitions =
          group_by_file
            (fun (d : _ O.definition) -> d.id.span)
            (O.all_definitions observation)
        in
        let outlines =
          Files.mapi (fun file source -> lazy (Typst.scan ~file source)) sources
        in
        let tokens =
          Files.mapi
            (fun file source ->
              lazy
                (Semantic_tokens.data ~source
                   ~starts:(Lazy.force (Files.find file lines))
                   ~outline:(Lazy.force (Files.find file outlines))
                   (entries file references)))
            sources
        in
        let current =
          {
            sources;
            observation;
            parsed;
            diagnostics;
            effective;
            lines;
            references;
            definitions;
            outlines;
            tokens;
          }
        in
        snapshot := Some current;
        current
  in
  let current () =
    match !snapshot with Some value -> value | None -> refresh ~reload:true ()
  in
  let notify method_ file version field value =
    send
      [
        ("method", str method_);
        ("params", obj [ ("uri", str (uri file)); ("version", version); (field, value) ]);
      ]
  in
  let published = ref Files.empty in
  let update ~reload () =
    let { observation; diagnostics; lines; references; _ } = refresh ~reload () in
    let by_file = group_by_file fst (problems observation diagnostics) in
    let graph = O.graph observation in
    published :=
      Files.mapi
        (fun file (source, version) ->
          let starts = Files.find file lines in
          let titles = reference_titles graph (entries file references) source in
          let diagnostics = entries file by_file in
          let previous = Files.find_opt file !published in
          let changed value project =
            match previous with
            | None -> true
            | Some ((old_version, _, _) as old) ->
                old_version <> version || project old <> value
          in
          if changed titles (fun (_, titles, _) -> titles) then begin
            let spans =
              titles
              |> List.map (fun (start, stop, written, label) ->
                  obj
                    [
                      ("range", range (Lazy.force starts) start stop);
                      ("source", str written);
                      ("label", str label);
                    ])
            in
            notify "ospero/titles" file version "spans" (list spans)
          end;
          if changed diagnostics (fun (_, _, diagnostics) -> diagnostics) then begin
            let items =
              diagnostics
              |> List.filter_map (fun (span, message) ->
                  Option.map
                    (fun (span : P.span) ->
                      obj
                        [
                          ("range", range (Lazy.force starts) span.start span.stop);
                          ("message", str message);
                          ("severity", int 1);
                          ("source", str "ospero");
                        ])
                    span)
            in
            notify "textDocument/publishDiagnostics" file version "diagnostics"
              (list items)
          end;
          (version, titles, diagnostics))
        !buffers
  in
  let request method_ params =
    let document () = member "textDocument" params in
    let file () = file_of (member "uri" (document ())) in
    let at file sources lines f =
      match Files.find_opt file sources with
      | Some source ->
          Option.fold ~none:`Null ~some:(f source)
            (offset source
               (Lazy.force (Files.find file lines))
               (member "position" params))
      | None -> `Null
    in
    match method_ with
    | "initialize" ->
        let capabilities = member "capabilities" params in
        let encodings = capabilities |> member "general" |> member "positionEncodings" in
        if
          not
            (match encodings with
            | `List values -> List.mem (str "utf-8") values
            | _ -> false)
        then invalid_arg "Ospero requires UTF-8 positions";
        snippets :=
          capabilities |> member "textDocument" |> member "completion"
          |> member "completionItem" |> member "snippetSupport" = bool true;
        obj
          [
            ( "capabilities",
              obj
                [
                  ("positionEncoding", str "utf-8");
                  ( "textDocumentSync",
                    obj
                      [ ("openClose", bool true); ("change", int 1); ("save", bool true) ]
                  );
                  ( "completionProvider",
                    obj
                      [
                        ( "triggerCharacters",
                          list (List.map str [ ":"; "/"; "["; "\""; "," ]) );
                      ] );
                  ( "semanticTokensProvider",
                    obj
                      [
                        ("full", bool true);
                        ( "legend",
                          obj
                            [
                              ( "tokenTypes",
                                list
                                  (List.map
                                     (fun (_, name) -> str name)
                                     Semantic_tokens.legend) );
                              ("tokenModifiers", list []);
                            ] );
                      ] );
                  ( "codeActionProvider",
                    obj [ ("codeActionKinds", list [ str Register_card.kind ]) ] );
                  ("hoverProvider", bool true);
                  ("definitionProvider", bool true);
                  ("referencesProvider", bool true);
                  ("workspaceSymbolProvider", bool true);
                ] );
          ]
    | "shutdown" -> `Null
    | "exit" -> raise End_of_file
    | "textDocument/didOpen" | "textDocument/didChange" ->
        let file = file () in
        let opening = method_ = "textDocument/didOpen" in
        if is_source directory file then begin
          let text =
            if opening then member "text" (document ())
            else
              params |> member "contentChanges" |> to_list |> List.rev |> List.hd
              |> member "text"
          in
          buffers :=
            Files.add file (to_string text, member "version" (document ())) !buffers;
          update ~reload:opening ()
        end;
        `Null
    | "textDocument/didSave" ->
        update ~reload:true ();
        `Null
    | "textDocument/didClose" ->
        let file = file () in
        buffers := Files.remove file !buffers;
        notify "textDocument/publishDiagnostics" file `Null "diagnostics" (list []);
        update ~reload:true ();
        `Null
    | "textDocument/codeAction"
      when match params |> member "context" |> member "only" with
           | `List kinds ->
               List.exists
                 (function
                   | `String kind ->
                       kind = Register_card.kind
                       || String.starts_with ~prefix:(kind ^ ".") Register_card.kind
                   | _ -> false)
                 kinds
           | _ -> true -> (
        let file = file () in
        let { sources; definitions; outlines; lines; _ } =
          if params |> member "context" |> member "triggerKind" = int 2 then current ()
          else refresh ~reload:true ()
        in
        match Files.find_opt file !buffers with
        | None -> list []
        | Some (source, version) ->
            let action =
              Option.bind
                (offset source
                   (Lazy.force (Files.find file lines))
                   (params |> member "range" |> member "start"))
                (fun at ->
                  Register_card.propose ~at ~sources
                    ~outline:(Lazy.force (Files.find file outlines))
                    (entries file definitions))
            in
            Option.to_list action
            |> List.map (fun (registration : Register_card.edit) ->
                let insert at text =
                  obj
                    [
                      ("range", range (Lazy.force (Files.find file lines)) at at);
                      ("newText", str text);
                    ]
                in
                let edits =
                  Option.to_list
                    (Option.map
                       (fun at ->
                         let newline =
                           match String.index_from_opt source at '\n' with
                           | Some ending when ending > at && source.[ending - 1] = '\r' ->
                               "\r\n"
                           | _ -> "\n"
                         in
                         insert at ("///" ^ newline))
                       registration.marker)
                  @ [ insert registration.label (" <" ^ registration.id ^ ">") ]
                in
                let change =
                  obj
                    [
                      ( "textDocument",
                        obj [ ("uri", str (uri file)); ("version", version) ] );
                      ("edits", list edits);
                    ]
                in
                obj
                  [
                    ("title", str ("Register child card " ^ registration.id));
                    ("kind", str Register_card.kind);
                    ("edit", obj [ ("documentChanges", list [ change ]) ]);
                  ])
            |> list)
    | "textDocument/codeAction" -> list []
    | "workspace/symbol" ->
        let { observation; lines; _ } = refresh ~reload:true () in
        let pattern =
          params |> member "query" |> to_string |> String.lowercase_ascii
          |> Str.regexp_string
        in
        let matches text =
          try
            ignore (Str.search_forward pattern (String.lowercase_ascii text) 0);
            true
          with Not_found -> false
        in
        Graph.vertices (O.graph observation)
        |> List.filter_map (fun (v : _ Graph.note Graph.vertex) ->
            let label = title v.note.title.text and id = name v.id in
            if matches label || matches id then
              location_of lines observation v.id
              |> Option.map (fun loc ->
                  obj
                    [
                      ("name", str label);
                      ("containerName", str id);
                      ("kind", int 13);
                      ("location", loc);
                    ])
            else None)
        |> list
    | "textDocument/semanticTokens/full" -> (
        match Files.find_opt (file ()) (current ()).tokens with
        | None -> `Null
        | Some data -> obj [ ("data", list (List.map int (Lazy.force data))) ])
    | "textDocument/completion" ->
        let file = file () in
        let { sources; observation; lines; outlines; _ } = current () in
        at file sources lines (fun source point ->
            Completion.items ~snippets:!snippets ~file ~source ~at:point
              ~outline:(Files.find file outlines) observation
            |> List.map (fun (i : Completion.item) ->
                obj
                  [
                    ("label", str i.label);
                    ("detail", str i.detail);
                    ("kind", int i.kind);
                    ("filterText", str i.filter);
                    ("insertTextFormat", int (if i.snippet then 2 else 1));
                    ( "textEdit",
                      obj
                        [
                          ( "range",
                            range (Lazy.force (Files.find file lines)) i.start i.stop );
                          ("newText", str i.text);
                        ] );
                  ])
            |> list)
    | "textDocument/hover" | "textDocument/definition" | "textDocument/references" ->
        let file = file () in
        let { sources; observation; effective; lines; references; definitions; _ } =
          current ()
        in
        at file sources lines (fun _ point ->
            match
              target_at (entries file references) (entries file definitions) file point
            with
            | None -> `Null
            | Some id when method_ = "textDocument/definition" ->
                Option.value ~default:`Null (location_of lines observation id)
            | Some id when method_ = "textDocument/hover" -> (
                match (Lazy.force effective) id with
                | None -> `Null
                | Some (note : _ Graph.note) ->
                    let lines = [ title note.title.text; name id ] in
                    let lines =
                      match note.metadata with
                      | Ok { tags = Some (_ :: _ as tags) } ->
                          lines @ [ "tags: " ^ String.concat ", " tags ]
                      | _ -> lines
                    in
                    obj
                      [
                        ( "contents",
                          obj
                            [
                              ("kind", str "plaintext");
                              ("value", str (String.concat "\n" lines));
                            ] );
                      ])
            | Some id ->
                let refs =
                  O.references_to observation id
                  |> List.filter_map (fun (r : _ O.reference) ->
                      Option.bind r.target.span (location lines))
                in
                let declarations =
                  if params |> member "context" |> member "includeDeclaration" = bool true
                  then Option.to_list (location_of lines observation id)
                  else []
                in
                list (declarations @ refs))
    | "ospero/deleteTarget" ->
        let file = file () in
        let { sources; observation; parsed; lines; _ } = refresh ~reload:true () in
        let saved =
          match Files.find_opt file !disk with
          | Some saved -> saved
          | None -> failwith "Save the card before deleting it"
        in
        let saved =
          if String.starts_with ~prefix:"\xef\xbb\xbf" saved then Completion.sub saved 3
          else saved
        in
        if Files.find_opt file sources <> Some saved then
          failwith "The saved card differs from its buffer. Reload or save it first";
        let root =
          match Files.find_opt file parsed with
          | Some ({ O.notes = [ root ]; _ }, _) -> root.value.id.value
          | _ -> failwith "Deletion requires a file with exactly one root card"
        in
        let root_decl =
          match definition observation root with
          | Some root -> root
          | None -> failwith "The root card identity is ambiguous"
        in
        let in_file (d : _ O.definition) =
          Option.fold ~none:false ~some:(fun (s : P.span) -> s.file = file) d.note
        in
        let definitions = List.filter in_file (O.all_definitions observation) in
        let ids =
          List.fold_left
            (fun ids (d : _ O.definition) -> Ids.add d.id.value ids)
            Ids.empty definitions
        in
        let external_reference (r : _ O.reference) =
          Ids.mem r.target.value ids
          && Option.fold ~none:true ~some:(fun (s : P.span) -> s.file <> file) r.call
        in
        let has_incoming observation =
          List.exists external_reference (O.references observation)
        in
        let saved_has_incoming () =
          let changed =
            Files.exists
              (fun path (text, _) -> Files.find_opt path !disk <> Some text)
              !buffers
          in
          if not changed then false
          else
            let batches = Files.mapi parse !disk |> Files.bindings |> List.map snd in
            has_incoming (fst (observe_batches batches))
        in
        if has_incoming observation || saved_has_incoming () then
          failwith "Another file references a card in this file";
        at file sources lines (fun _ point ->
            if
              List.exists
                (fun (d : _ O.definition) ->
                  d.id.value <> root && at_span file point d.note)
                definitions
            then failwith "Move to the root card before deleting its file";
            let label =
              match root_decl.title with
              | Some span ->
                  title (Completion.slice (Files.find file sources) span.start span.stop)
              | None -> name root
            in
            obj [ ("id", str (name root)); ("title", str label) ])
    | _ -> raise Not_found
  in
  let handle json =
    let id = member "id" json in
    let respond fields = if id <> `Null then send (("id", id) :: fields) in
    let error code message =
      if id = `Null then prerr_endline message
      else respond [ ("error", obj [ ("code", int code); ("message", str message) ]) ]
    in
    try
      respond
        [ ("result", request (to_string (member "method" json)) (member "params" json)) ]
    with
    | Not_found -> if id <> `Null then error (-32601) "Method not found"
    | Type_error (message, _) | Invalid_argument message -> error (-32602) message
    | Failure message | Sys_error message -> error (-32603) message
    | Unix.Unix_error (code, _, path) ->
        error (-32603) (path ^ ": " ^ Unix.error_message code)
  in
  try
    while true do
      handle (receive ())
    done
  with End_of_file -> ()

let () =
  match Array.to_list Sys.argv with
  | [ _; root ] -> serve (Unix.realpath root)
  | _ ->
      prerr_endline "usage: card_lsp WORKSPACE";
      exit 1
