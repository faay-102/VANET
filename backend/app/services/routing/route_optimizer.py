import time
import sys
import uuid
from datetime import datetime, timezone
from typing import Dict, Any, List, Optional
import networkx as nx
from app.services.routing.graph_builder import VANETGraphBuilder
from app.services.routing.route_scorer import RouteScorer
from app.services.routing.dijkstra import DijkstraPathfinder
from app.services.routing.astar import AStarPathfinder
from app.services.routing.eta_estimator import ETAEstimator
from app.services.routing.accident_analyzer import AccidentAnalyzer
from app.services.routing.route_config import SIM_NODE_METADATA


class RouteOptimizer:
    """
    Orchestration class executing Dijkstra and A* routing models on the simulated urban road graph,
    accounting for accidents and congestion, and returning ranked route alternatives
    with estimated distances and ETAs.
    """

    def __init__(self):
        self.builder = VANETGraphBuilder()
        self.scorer = RouteScorer()
        self.dijkstra = DijkstraPathfinder()
        self.astar = AStarPathfinder()
        self.eta_estimator = ETAEstimator()
        self.accident_analyzer = AccidentAnalyzer()
        self.graph = self.builder.build_default_network()

    def _compute_path_distance_km(self, path: List[str]) -> float:
        total = 0.0
        for i in range(len(path) - 1):
            if self.graph.has_edge(path[i], path[i + 1]):
                total += float(self.graph[path[i]][path[i + 1]].get("distance", 0.0))
        return round(total, 2)

    def _compute_path_avg_congestion(self, path: List[str]) -> float:
        if len(path) < 2:
            return 0.0
        vals = []
        for i in range(len(path) - 1):
            if self.graph.has_edge(path[i], path[i + 1]):
                vals.append(float(self.graph[path[i]][path[i + 1]].get("traffic_density", 20.0)))
        return round(sum(vals) / len(vals), 1) if vals else 0.0

    def _build_open_graph(self) -> nx.Graph:
        """Returns a graph copy containing only unblocked (OPEN) road segments."""
        open_graph = self.graph.copy()
        blocked_edges = [
            (u, v)
            for u, v, attrs in open_graph.edges(data=True)
            if attrs.get("road_status") == "BLOCKED"
        ]
        open_graph.remove_edges_from(blocked_edges)
        return open_graph

    def get_ranked_alternatives(
        self,
        source: str,
        destination: str,
        primary_path: List[str],
        max_alternatives: int = 3,
        search_graph: Optional[nx.Graph] = None,
    ) -> List[Dict[str, Any]]:
        """Computes up to max_alternatives distinct safe paths sorted by cost."""
        base_graph = search_graph if search_graph is not None else self._build_open_graph()
        seen = {tuple(primary_path)}
        alternatives: List[Dict[str, Any]] = []

        # Generate distinct detours by temporarily removing each edge along primary_path
        for i in range(len(primary_path) - 1):
            u, v = primary_path[i], primary_path[i + 1]
            temp_graph = base_graph.copy()
            if temp_graph.has_edge(u, v):
                temp_graph.remove_edge(u, v)
            alt_path, alt_len, alt_cost = self.dijkstra.find_route(temp_graph, source, destination)
            if alt_path and tuple(alt_path) not in seen:
                seen.add(tuple(alt_path))
                alt_eta = self.eta_estimator.estimate_route_eta(base_graph, alt_path)
                avg_cong = self._compute_path_avg_congestion(alt_path)
                alternatives.append({
                    "path": alt_path,
                    "path_names": [
                        SIM_NODE_METADATA.get(n, {}).get("short_name", n)
                        for n in alt_path
                    ],
                    "distance_km": round(float(alt_len), 2),
                    "eta_min": round(float(alt_eta), 1),
                    "cost": round(float(alt_cost), 2),
                    "avg_congestion": avg_cong,
                    "note": (
                        "Low-congestion backup corridor"
                        if avg_cong < 40.0
                        else "Alternative detour (moderate/heavy traffic)"
                    ),
                })

        alternatives.sort(key=lambda r: r["cost"])
        return alternatives[:max_alternatives]

    def optimize_route(
        self,
        vehicle_id: str,
        source: str,
        destination: str,
        accident_roads: Optional[List[str]] = None,
        vehicle_type: str = "Standard",
        algorithm: str = "astar",
        congestion_overrides: Optional[Dict[str, float]] = None,
    ) -> Dict[str, Any]:
        """
        Executes Dijkstra & A* pathfinding, applies live accident blockages & congestion,
        and returns primary route + ranked alternatives with distances & ETAs.
        """
        # 1. Apply congestion overrides if provided
        if congestion_overrides:
            for _, _, attrs in self.graph.edges(data=True):
                rid = attrs.get("road_id")
                if rid in congestion_overrides:
                    attrs["traffic_density"] = max(0.0, min(100.0, float(congestion_overrides[rid])))

        # 2. Apply accident blockages
        if accident_roads:
            for road in accident_roads:
                self.accident_analyzer.register_accident_on_road(self.graph, road)

        # 3. Recalculate edge costs with vehicle type priority & congestion weights
        self.scorer.apply_costs_to_graph(self.graph, vehicle_type=vehicle_type)

        # Exclude all BLOCKED road segments so A* & Dijkstra never route through closed roads
        open_graph = self._build_open_graph()

        # Warm up
        self.dijkstra.find_route(open_graph, source, destination)
        self.astar.find_route(open_graph, source, destination)

        # 4. Run Dijkstra & A* strictly on unblocked roads
        t0 = time.perf_counter_ns()
        d_path, d_len, d_cost = self.dijkstra.find_route(open_graph, source, destination)
        d_time = time.perf_counter_ns() - t0

        t1 = time.perf_counter_ns()
        a_path, a_len, a_cost = self.astar.find_route(open_graph, source, destination)
        a_time = time.perf_counter_ns() - t1

        use_astar = algorithm.strip().lower() in ("astar", "a*", "a_star")
        primary_path = a_path if (use_astar and a_path) else d_path
        primary_len = a_len if (use_astar and a_path) else d_len
        algo_used = "A*" if (use_astar and a_path) else "Dijkstra"

        if not primary_path:
            if accident_roads:
                for road in accident_roads:
                    self.accident_analyzer.clear_accident_on_road(self.graph, road)
            return {
                "id": str(uuid.uuid4()),
                "vehicle_id": vehicle_id,
                "source": source,
                "destination": destination,
                "algorithm_used": algo_used,
                "recommended_route": [],
                "alternative_route": [],
                "alternatives": [],
                "distance_km": 0.0,
                "eta": 0.0,
                "reason": "No viable route exists. All connection segments between source and destination are blocked.",
                "timestamp": datetime.now(timezone.utc).isoformat(),
                "comparison": {},
            }

        # 5. Estimate travel time & ranked alternatives (also strictly avoiding blocked roads)
        eta = self.eta_estimator.estimate_route_eta(open_graph, primary_path)
        ranked_alts = self.get_ranked_alternatives(
            source, destination, primary_path, search_graph=open_graph
        )
        alt_path = ranked_alts[0]["path"] if ranked_alts else primary_path
        alt_distance = ranked_alts[0]["distance_km"] if ranked_alts else round(float(primary_len), 2)
        alt_eta = ranked_alts[0]["eta_min"] if ranked_alts else eta

        # 6. Generate explanation
        chosen_edges = {
            tuple(sorted([primary_path[i], primary_path[i + 1]]))
            for i in range(len(primary_path) - 1)
        }
        candidate_nodes = set(primary_path).union(set(alt_path))
        bypassed_congested = []
        traveling_congested = []
        for u, v, attrs in self.graph.edges(data=True):
            edge_id = attrs.get("road_name", attrs.get("road_id", f"ROAD_{u}{v}"))
            if attrs.get("traffic_density", 0.0) >= 70.0:
                if tuple(sorted([u, v])) in chosen_edges:
                    traveling_congested.append(edge_id)
                elif u in candidate_nodes and v in candidate_nodes:
                    bypassed_congested.append(edge_id)

        if accident_roads:
            reason = (
                f"{algo_used} computed safe detour avoiding blocked segments: "
                f"{', '.join(accident_roads)}."
            )
        elif bypassed_congested:
            reason = (
                f"{algo_used} selected low-congestion corridor bypassing heavy traffic on: "
                f"{', '.join(bypassed_congested)}."
            )
        elif traveling_congested:
            reason = (
                f"{algo_used} selected fastest available path (expected delay on: "
                f"{', '.join(traveling_congested)})."
            )
        else:
            reason = f"{algo_used} selected shortest open corridor with low congestion."

        comparison_record = {
            "dijkstra": {
                "path": d_path,
                "length_km": round(float(d_len), 2),
                "cost": round(float(d_cost), 2),
                "time_ns": d_time,
                "memory_bytes": sys.getsizeof(d_path),
            },
            "astar": {
                "path": a_path,
                "length_km": round(float(a_len), 2),
                "cost": round(float(a_cost), 2),
                "time_ns": a_time,
                "memory_bytes": sys.getsizeof(a_path),
            },
        }

        if accident_roads:
            for road in accident_roads:
                self.accident_analyzer.clear_accident_on_road(self.graph, road)

        return {
            "id": str(uuid.uuid4()),
            "vehicle_id": vehicle_id,
            "source": source,
            "destination": destination,
            "algorithm_used": algo_used,
            "recommended_route": primary_path,
            "distance_km": round(float(primary_len), 2),
            "alternative_route": alt_path,
            "alternative_distance_km": alt_distance,
            "alternative_eta": alt_eta,
            "alternatives": ranked_alts,
            "eta": eta,
            "reason": reason,
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "comparison": comparison_record,
        }
