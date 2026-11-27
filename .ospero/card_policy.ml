open Ospero.Core
open Cards

let invocation name = Result.get_ok (Policy.Invocation_id.of_string name)
let input = invocation "observation"
let inheritance = invocation "inherit-tags"

let calls observation =
  let definition =
    Policy.make (Cons Nil) (fun (graph, ()) ->
        let inherited = Hashtbl.create 16 in
        let note id : metadata Frontend.decoded Graph.note =
          (Option.get (Graph.find_vertex graph id)).note
        in
        let rec effective_tags id =
          match Hashtbl.find_opt inherited id with
          | Some tags -> tags
          | None ->
              let value =
                match (note id).metadata with
                | Ok { tags = None } -> (
                    match Option.join (O.generated_from observation id) with
                    | None -> Ok None
                    | Some parent -> effective_tags parent.source)
                | metadata -> Result.map (fun metadata -> metadata.tags) metadata
              in
              Hashtbl.add inherited id value;
              value
        in
        {
          Policy.vertex =
            (fun id ->
              let card = note id in
              let metadata = Result.map (fun tags -> { tags }) (effective_tags id) in
              { card with metadata });
          edge = (fun id -> (Option.get (Graph.find_edge graph id)).relation);
        })
  in
  [ { Policy.id = inheritance; inputs = [ input ]; definition } ]

let notes observation =
  let graph = O.graph observation in
  let has_children =
    Graph.vertices graph
    |> List.exists (fun (v : _ Graph.vertex) ->
        Option.is_some (Option.join (O.generated_from observation v.id)))
  in
  if not has_children then fun id ->
    Option.map (fun (v : _ Graph.vertex) -> v.note) (Graph.find_vertex graph id)
  else
    match Policy_wiring.compile_observation ~observation ~input ~calls with
    | Error _ -> failwith "Invalid card inheritance wiring"
    | Ok compiled -> (
        let outcome = List.assoc inheritance (Policy_wiring.evaluate compiled) in
        match outcome.result with
        | Success state -> (
            fun id ->
              match Policy.State.vertex state id with
              | Some (Ready note | Degraded (note, _)) -> Some note
              | _ -> None)
        | Error _ -> failwith "Card inheritance policy failed")
