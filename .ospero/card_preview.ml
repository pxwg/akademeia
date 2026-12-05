open Ospero.Core
open Cards

let fail format = Printf.ksprintf failwith format
let read file = In_channel.with_open_bin file In_channel.input_all

let escape text =
  String.to_seq text |> List.of_seq
  |> List.map (function
    | '&' -> "&amp;" | '<' -> "&lt;" | '>' -> "&gt;" | '"' -> "&quot;"
    | c -> String.make 1 c)
  |> String.concat ""

let json_string s = Yojson.Safe.to_string (`String s)

let safe_json json =
  Str.global_replace (Str.regexp_string "<") "\\u003c" (Yojson.Safe.to_string json)

let base64_encode s =
  let table = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/" in
  let len = String.length s in
  let buf = Buffer.create (((len + 2) / 3) * 4) in
  let rec loop i =
    if i >= len then Buffer.contents buf
    else
      let b0 = Char.code s.[i] in
      let b1 = if i + 1 < len then Char.code s.[i + 1] else 0 in
      let b2 = if i + 2 < len then Char.code s.[i + 2] else 0 in
      let n = (b0 lsl 16) lor (b1 lsl 8) lor b2 in
      Buffer.add_char buf table.[(n lsr 18) land 63];
      Buffer.add_char buf table.[(n lsr 12) land 63];
      Buffer.add_char buf (if i + 1 < len then table.[(n lsr 6) land 63] else '=');
      Buffer.add_char buf (if i + 2 < len then table.[n land 63] else '=');
      loop (i + 3)
  in
  loop 0

let inline_fonts reader_dir css =
  let re = Str.regexp {|url("\./fonts/\([^"]+\)")|} in
  Str.global_substitute re
    (fun text ->
      let name = Str.matched_group 1 text in
      let path = Filename.concat (Filename.concat reader_dir "fonts") name in
      if Sys.file_exists path then
        "url(\"data:font/woff2;base64," ^ base64_encode (read path) ^ "\")"
      else Str.matched_string text)
    css

let dedup items =
  let seen = Hashtbl.create 16 in
  List.filter
    (fun item ->
      if Hashtbl.mem seen item then false
      else (
        Hashtbl.add seen item ();
        true))
    items

let run_filter ~prog ~argv ~input_text =
  let input = Filename.temp_file "akademeia-in" ".tmp" in
  let output = Filename.temp_file "akademeia-out" ".tmp" in
  Fun.protect
    ~finally:(fun () ->
      if Sys.file_exists input then Sys.remove input;
      if Sys.file_exists output then Sys.remove output)
    (fun () ->
      Out_channel.with_open_bin input (fun oc -> output_string oc input_text);
      let input_fd = Unix.openfile input [ Unix.O_RDONLY ] 0 in
      let output_fd = Unix.openfile output [ Unix.O_WRONLY; Unix.O_TRUNC ] 0 in
      let pid =
        Fun.protect
          ~finally:(fun () ->
            Unix.close input_fd;
            Unix.close output_fd)
          (fun () -> Unix.create_process prog argv input_fd output_fd Unix.stderr)
      in
      match Unix.waitpid [] pid with
      | _, Unix.WEXITED 0 -> Ok (read output)
      | _ -> Error ())

let compile root registry source =
  let argv =
    [|
      "typst"; "compile"; "--root"; root; "--features"; "html"; "--format"; "html";
      "--input"; "akademeia-registry=" ^ registry; "-"; "-";
    |]
  in
  match run_filter ~prog:"typst" ~argv ~input_text:source with
  | Ok html -> html
  | Error () -> fail "Typst could not render Akademeia preview"

let typeset_math reader_dir html =
  let script = Filename.concat reader_dir "typeset_math.mjs" in
  if not (Sys.file_exists script) then html
  else
    try
      match run_filter ~prog:"node" ~argv:[| "node"; script |] ~input_text:html with
      | Ok rendered -> rendered
      | Error () ->
          prerr_endline "akademeia preview: MathJax typesetting failed; keeping native MathML.";
          html
    with Unix.Unix_error _ ->
      prerr_endline "akademeia preview: node not found; keeping native MathML.";
      html

let write path body =
  let dir = Filename.dirname path in
  let staged, channel = Filename.open_temp_file ~temp_dir:dir ".akademeia-" ".tmp" in
  Fun.protect
    ~finally:(fun () ->
      close_out_noerr channel;
      if Sys.file_exists staged then Sys.remove staged)
    (fun () ->
      output_string channel body;
      close_out channel;
      Unix.chmod staged 0o644;
      Unix.rename staged path)

let render root obs =
  let graph = O.graph obs in
  let vertices = Graph.vertices graph in
  let effective_note = Card_policy.notes obs in
  let raw_titles = Hashtbl.create (List.length vertices) in
  let card_tags = Hashtbl.create (List.length vertices) in
  List.iter
    (fun (v : _ Graph.note Graph.vertex) ->
      let id = name v.id in
      Hashtbl.replace raw_titles id (title v.note.title.text);
      let tags =
        match effective_note v.id with
        | Some { metadata = Ok { tags = Some ts }; _ } -> ts
        | _ -> []
      in
      Hashtbl.replace card_tags id tags)
    vertices;
  (* Resolve @zk:id[supp] and @zk:id inside titles to plain text for search,
     spines, and link labels, while keeping Typst markup for heading rendering. *)
  let zk_ref_re = Str.regexp {|@zk:\([A-Za-z0-9_.:-]+\)\(\[\([^]]*\)\]\)?|} in
  let rec plain_title visited id =
    if List.mem id visited then id
    else
      match Hashtbl.find_opt raw_titles id with
      | None -> id
      | Some raw ->
          Str.global_substitute zk_ref_re
            (fun s ->
              let target = Str.matched_group 1 s in
              let supp = try Str.matched_group 3 s with Not_found -> "" in
              if supp <> "" then supp else plain_title (id :: visited) target)
            raw
  in
  let plain_titles = Hashtbl.create (List.length vertices) in
  List.iter
    (fun (v : _ Graph.note Graph.vertex) ->
      let id = name v.id in
      Hashtbl.replace plain_titles id (plain_title [] id))
    vertices;
  let registry =
    vertices
    |> List.map (fun (v : _ Graph.note Graph.vertex) ->
        let id = name v.id in
        (id, `Assoc [ ("title", `String (Hashtbl.find plain_titles id)) ]))
    |> fun assoc -> Yojson.Safe.to_string (`Assoc assoc)
  in
  let all_cards =
    vertices |> List.map (fun (v : _ Graph.note Graph.vertex) -> (v.id, name v.id))
  in
  let home, others = List.partition (fun (_, id) -> id = "home") all_cards in
  let home_id =
    match home with
    | [ (vid, "home") ] -> vid
    | _ -> fail "notes/home.typ must declare one card named home"
  in
  let ordered = (home_id, "home") :: others in
  let card_order = List.map snd ordered in
  let card_set = Hashtbl.create (List.length ordered) in
  List.iter (fun (_, id) -> Hashtbl.replace card_set id ()) ordered;
  let all_edges =
    let graph_edges =
      Graph.edges graph
      |> List.filter_map (fun (e : relation Graph.edge) ->
          let s = name e.source and t = name e.target in
          if s <> t && Hashtbl.mem card_set s && Hashtbl.mem card_set t then
            Some (s, t, e.relation = Inclusion)
          else None)
    in
    let nested_edges =
      ordered
      |> List.filter_map (fun (vid, id) ->
          match Option.join (O.generated_from obs vid) with
          | Some gen ->
              let p = name gen.source in
              if p <> id && Hashtbl.mem card_set p then Some (p, id, true) else None
          | None -> None)
    in
    graph_edges @ nested_edges
  in
  let parents_of id =
    dedup (List.filter_map (fun (s, t, inc) -> if t = id && inc then Some s else None) all_edges)
  in
  let included_by = Hashtbl.create (List.length ordered) in
  List.iter
    (fun (source, target, includes) ->
      if includes then
        let targets = Option.value (Hashtbl.find_opt included_by source) ~default:[] in
        Hashtbl.replace included_by source (target :: targets))
    all_edges;
  let relationships = Hashtbl.create (List.length ordered) in
  List.iter
    (fun (_, id) ->
      (* The card and its included prose form the boundary for both lists. *)
      let included = Hashtbl.create 16 in
      let rec visit card =
        if not (Hashtbl.mem included card) then begin
          Hashtbl.add included card ();
          List.iter visit (Option.value (Hashtbl.find_opt included_by card) ~default:[])
        end
      in
      visit id;
      let backlinks, related =
        List.fold_left
          (fun (backlinks, related) (source, target, _) ->
            match (Hashtbl.mem included source, Hashtbl.mem included target) with
            | false, true -> (source :: backlinks, related)
            | true, false -> (backlinks, target :: related)
            | _ -> (backlinks, related))
          ([], []) all_edges
      in
      Hashtbl.add relationships id (dedup (List.rev backlinks), dedup (List.rev related)))
    ordered;
  let context_of id =
    let visited = Hashtbl.create 16 and roots = Hashtbl.create 4 in
    let rec visit node =
      if not (Hashtbl.mem visited node) then begin
        Hashtbl.add visited node ();
        match parents_of node with
        | [] -> Hashtbl.replace roots node ()
        | ps -> List.iter visit ps
      end
    in
    List.iter visit (parents_of id);
    Hashtbl.remove roots id;
    List.filter (Hashtbl.mem roots) card_order
  in
  let files = Hashtbl.create 32 in
  let slice (span : P.span) =
    let text =
      match Hashtbl.find_opt files span.file with
      | Some text -> text
      | None ->
          let text = read span.file in
          Hashtbl.add files span.file text;
          text
    in
    String.sub text span.start (span.stop - span.start)
  in
  let id_span vid =
    match definition obs vid with Some d -> d.id.span | None -> None
  in
  let is_in_title vid (span : P.span) =
    match id_span vid with
    | Some heading_id -> heading_id.file = span.file && span.stop <= heading_id.stop
    | None -> false
  in
  let slug out id =
    let href = if id = "home" then "#" else "#stack=" ^ id in
    Printf.bprintf out
      "#html.elem(\"span\", attrs: (class: \"slug\"))[#html.elem(\"span\", attrs: (class: \"zk-link\", \"data-zk-source\": %s, \"data-zk-target\": %s))[#html.elem(\"a\", attrs: (href: %s, \"data-card\": %s), %s)]]"
      (json_string id) (json_string id) (json_string href) (json_string id)
      (json_string ("[" ^ id ^ "]"))
  in
  let embed_id out id =
    let raw = Option.value (Hashtbl.find_opt raw_titles id) ~default:id in
    Printf.bprintf out
      "#html.elem(\"section\", attrs: (class: \"block\", \"data-zk-node\": %s))[#html.elem(\"details\", attrs: (\"data-embed\": %s, \"data-zk-include\": %s, \"data-zk-level\": \"2\"))[#html.elem(\"summary\")[#html.elem(\"header\")[#html.elem(\"h2\")[#title-refs[%s] "
      (json_string id) (json_string id) (json_string id) raw;
    slug out id;
    Buffer.add_string out "]]]]]"
  in
  let embed out target = embed_id out (name target) in
  let backmatter_group out heading ids =
    if ids <> [] then begin
      Printf.bprintf out
        "#html.elem(\"section\", attrs: (class: \"block\"))[#html.elem(\"details\", attrs: (open: \"\"))[#html.elem(\"summary\")[#html.elem(\"header\")[#html.elem(\"h1\", %s)]]"
        (json_string heading);
      List.iter (embed_id out) ids;
      Buffer.add_string out "]]"
    end
  in
  let article out vid id =
    let raw = Option.value (Hashtbl.find_opt raw_titles id) ~default:id in
    let tags = Option.value (Hashtbl.find_opt card_tags id) ~default:[] in
    let ctx = context_of id in
    let backlinks, related = Hashtbl.find relationships id in
    Printf.bprintf out
      "#html.elem(\"article\")[#html.elem(\"section\", attrs: (\"data-zk-node\": %s))[#html.elem(\"details\", attrs: (open: \"\", \"data-zk-view\": \"preview expand\"))[#html.elem(\"summary\")[#html.elem(\"header\")[#html.elem(\"h1\")[#title-refs[%s] "
      (json_string id) raw;
    slug out id;
    Buffer.add_string out "]";
    if tags <> [] then begin
      Buffer.add_string out "#html.elem(\"div\", attrs: (class: \"metadata\"))[#html.elem(\"ul\")[";
      List.iter
        (fun tag ->
          Printf.bprintf out "#html.elem(\"li\", attrs: (class: \"meta-item\"), %s)"
            (json_string tag))
        tags;
      Buffer.add_string out "]]"
    end;
    Buffer.add_string out "]]#html.elem(\"div\", attrs: (\"data-zk-main\": \"\"))[\n";
    Option.value (O.body obs vid) ~default:[]
    |> List.iter (fun (part : _ P.located) ->
        match (part.value, part.span) with
        | O.Observed.Consume _, Some span when is_in_title vid span -> ()
        | O.Observed.Text text, _ -> Buffer.add_string out text.text
        | O.Observed.Consume (Nested_card cid), _ ->
            Buffer.add_char out '\n';
            embed out cid;
            Buffer.add_char out '\n'
        | O.Observed.Consume (Embed_card _), Some span ->
            Buffer.add_char out '\n';
            Buffer.add_string out (slice span);
            Buffer.add_char out '\n'
        | O.Observed.Consume (Embed_card cid), None ->
            Buffer.add_char out '\n';
            embed out cid;
            Buffer.add_char out '\n'
        | O.Observed.Consume (Link_ref _), Some span -> Buffer.add_string out (slice span)
        | O.Observed.Consume (Link_ref cid), None ->
            Printf.bprintf out "#card-link(%s, auto)" (json_string (name cid)));
    Buffer.add_string out "\n]]#html.elem(\"footer\")[";
    backmatter_group out "Context" ctx;
    if id <> "home" then begin
      backmatter_group out "Backlinks" backlinks;
      backmatter_group out "Related" related
    end;
    Buffer.add_string out "]]]\n"
  in
  let source = Buffer.create 4096 in
  Buffer.add_string source
    "#import \"/.ospero/card.typ\": card-link, card-links, title-refs, include-note, html-rules\n\
     #set text(lang: \"zh\")\n\
     #show heading: it => html.elem(\"h\" + str(calc.min(6, it.level)), it.body)\n\
     #show: html-rules\n\
     #show: card-links\n";
  Buffer.add_string source
    "#html.elem(\"main\", attrs: (class: \"zk-stack\"))[\n\
     #html.elem(\"section\", attrs: (class: \"zk-pane\", \"data-node\": \"home\"))[\n";
  article source home_id "home";
  Buffer.add_string source "]\n]\n";
  List.iter
    (fun (vid, id) ->
      Printf.bprintf source "#html.elem(\"template\", attrs: (\"data-id\": %s))[\n"
        (json_string id);
      article source vid id;
      Buffer.add_string source "]\n")
    others;
  let reader_dir = Filename.concat (Filename.concat root ".ospero") "reader" in
  let html = compile root registry (Buffer.contents source) |> typeset_math reader_dir in
  let manifest =
    `List
      (List.map
         (fun (_, id) ->
           let tags = Option.value (Hashtbl.find_opt card_tags id) ~default:[] in
           let backlinks, related = Hashtbl.find relationships id in
           `Assoc
             [
               ("id", `String id);
               ("title", `String (Hashtbl.find plain_titles id));
               ("tags", `List (List.map (fun s -> `String s) tags));
               ("context", `List (List.map (fun s -> `String s) (context_of id)));
               ("backlinks", `List (List.map (fun s -> `String s) backlinks));
               ("links", `List (List.map (fun s -> `String s) related));
             ])
         ordered)
  in
  let assets name = read (Filename.concat reader_dir name) in
  let css = inline_fonts reader_dir (assets "reader.css") in
  let replace tag text html = Str.replace_first (Str.regexp_string tag) text html in
  let inject tag content html =
    let i = Str.search_forward (Str.regexp_string tag) html 0 in
    String.sub html 0 i ^ content ^ String.sub html i (String.length html - i)
  in
  let home_title = Hashtbl.find plain_titles "home" in
  let bar =
    "<body><header class=\"zk-bar\">"
    ^ "<a class=\"zk-home\" href=\"#\" title=\"回到首页\">« " ^ escape home_title ^ "</a>"
    ^ "<button class=\"zk-search\" type=\"button\" title=\"搜索卡片\">Search <kbd>⌘K</kbd></button>"
    ^ "</header>"
  in
  let palette =
    "<dialog class=\"zk-palette\" aria-label=\"搜索卡片\">"
    ^ "<input type=\"text\" placeholder=\"输入卡片标题、ID 或标签…\" autocomplete=\"off\">"
    ^ "<ul role=\"listbox\"></ul>"
    ^ "</dialog>"
  in
  html
  |> replace "<body>" bar
  |> inject "</head>"
       ("<title>" ^ escape home_title ^ "</title><style>" ^ css ^ "</style>")
  |> inject "</body>"
       (palette ^ "<script type=\"application/json\" id=\"zk-manifest\">"
      ^ safe_json manifest ^ "</script><script>" ^ assets "reader.js" ^ "</script>")

let run root output =
  let root = Unix.realpath root in
  let notes_dir = Filename.concat root "notes" in
  let files = disk_sources notes_dir in
  if Files.is_empty files then fail "no Typst cards in %s" notes_dir;
  let batches = Files.bindings files |> List.map (fun (file, text) -> parse file text) in
  let projects, diagnostics = List.split batches in
  let notes = List.concat_map (fun p -> p.O.notes) projects in
  let identities = List.concat_map (fun p -> p.O.identities) projects in
  let obs = observe { O.notes; identities } in
  match problems obs (List.concat diagnostics) with
  | [] ->
      let html = render root obs in
      write output html
  | issues ->
      List.iter
        (fun (span, message) ->
          let location =
            match span with
            | None -> root
            | Some (span : P.span) ->
                let source = Files.find span.file files in
                let line = ref 1 and start = ref 0 in
                for i = 0 to span.start - 1 do
                  if source.[i] = '\n' then (
                    incr line;
                    start := i + 1)
                done;
                Printf.sprintf "%s:%d:%d" span.file !line (span.start - !start + 1)
          in
          Printf.eprintf "%s: %s\n" location message)
        issues;
      exit 1

let () =
  match Array.to_list Sys.argv with
  | [ _; root; output ] -> (
      try run root output with
      | Failure message | Sys_error message ->
          prerr_endline message;
          exit 1
      | Unix.Unix_error (code, _, path) ->
          Printf.eprintf "%s: %s\n" path (Unix.error_message code);
          exit 1)
  | _ ->
      prerr_endline "usage: card_preview ROOT OUTPUT";
      exit 2
