import Foundation
import CoreLocation

class RoutingEngine {
    private let graph: RoadGraph
    private var adjacencyList: [String: [RoadEdge]] = [:]
    private var nodesById: [String: RoadNode] = [:]
    
    init(graph: RoadGraph) {
        self.graph = graph
        self.setup()
    }
    
    private func setup() {
        for node in graph.nodes {
            nodesById[node.id] = node
        }
        
        for edge in graph.edges {
            adjacencyList[edge.from, default: []].append(edge)
            let revEdge = RoadEdge(id: "\(edge.id)_rev", from: edge.to, to: edge.from, distance: edge.distance)
            adjacencyList[edge.to, default: []].append(revEdge)
        }
    }
    
    func findSafestPath(from sourceId: String, 
                        to destinationId: String, 
                        safetyEngine: SafetyEngine,
                        sensitivity: Double) -> [RoadNode]? {
        
        guard nodesById[sourceId] != nil, nodesById[destinationId] != nil else { return nil }
        
        var distances: [String: Double] = [sourceId: 0]
        var previousNodes: [String: String] = [:]
        var priorityQueue: Set<String> = [sourceId]
        
        while !priorityQueue.isEmpty {
            let currentId = priorityQueue.min { distances[$0, default: .infinity] < distances[$1, default: .infinity] }!
            priorityQueue.remove(currentId)
            
            if currentId == destinationId {
                return reconstructPath(previousNodes, currentId)
            }
            
            guard let edges = adjacencyList[currentId] else { continue }
            
            for edge in edges {
                let weight = safetyEngine.calculateWeight(for: edge, toNode: nodesById[edge.to]!, sensitivity: sensitivity)
                let totalDistance = distances[currentId, default: .infinity] + weight
                
                if totalDistance < distances[edge.to, default: .infinity] {
                    distances[edge.to] = totalDistance
                    previousNodes[edge.to] = currentId
                    priorityQueue.insert(edge.to)
                }
            }
        }
        
        return nil
    }
    
    private func reconstructPath(_ previousNodes: [String: String], _ currentId: String) -> [RoadNode] {
        var path: [RoadNode] = []
        var curr = currentId
        
        while let prev = previousNodes[curr] {
            path.append(nodesById[curr]!)
            curr = prev
        }
        
        path.append(nodesById[curr]!)
        return path.reversed()
    }
    
    func getNode(byName name: String) -> RoadNode? {
        let target = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return graph.nodes.first { 
            $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == target ||
            $0.name.lowercased().contains(target) && target.count > 3
        }
    }
    
    func getAllLocationNames() -> [String] {
        return graph.nodes.map { $0.name }.sorted()
    }
    
    func allNodes() -> [RoadNode] {
        return graph.nodes
    }
}
