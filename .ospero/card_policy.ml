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

let graph observation =
  match Policy_wiring.compile_observation ~observation ~input ~calls with
  | Error _ -> failwith "Invalid card inheritance wiring"
  | Ok compiled -> (
      let outcome = List.assoc inheritance (Policy_wiring.evaluate compiled) in
      match outcome.result with
      | Success state -> Option.get (Policy.State.graph state)
      | Error _ -> failwith "Card inheritance policy failed")
