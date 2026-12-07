import networkx as nx
from app.services.routing.route_config import SIM_NODE_METADATA


class VANETGraphBuilder:
    """
    Builds and maintains the NetworkX Graph layout representing a synthetic simulated
    urban road network (intersections A..F and arterial corridors) with kinematic attributes.
    """

    def __init__(self):
        self.graph = nx.Graph()

    def build_default_network(self) -> nx.Graph:
        """
        Populates simulated urban intersections (A..F) and named arterial corridors with:
        distance (km), speed_limit (km/h), traffic_density (0-100), road_status (OPEN/BLOCKED).
        """
        for node_id, meta in SIM_NODE_METADATA.items():
            self.graph.add_node(node_id, **meta)

        edges = [
            (
                "A", "B",
                {
                    "road_id": "ROAD_AB",
                    "road_name": "North Arterial Blvd",
                    "distance": 4.2,
                    "speed_limit": 70.0,
                    "traffic_density": 15.0,
                    "road_status": "OPEN",
                    "accident_status": False,
                },
            ),
            (
                "A", "D",
                {
                    "road_id": "ROAD_AD",
                    "road_name": "South Ring Road",
                    "distance": 4.6,
                    "speed_limit": 55.0,
                    "traffic_density": 20.0,
                    "road_status": "OPEN",
                    "accident_status": False,
                },
            ),
            (
                "B", "C",
                {
                    "road_id": "ROAD_BC",
                    "road_name": "North Connector Ave",
                    "distance": 3.5,
                    "speed_limit": 60.0,
                    "traffic_density": 80.0,
                    "road_status": "OPEN",
                    "accident_status": False,
                },
            ),
            (
                "D", "C",
                {
                    "road_id": "ROAD_DC",
                    "road_name": "West Central Ave",
                    "distance": 3.8,
                    "speed_limit": 50.0,
                    "traffic_density": 18.0,
                    "road_status": "OPEN",
                    "accident_status": False,
                },
            ),
            (
                "C", "E",
                {
                    "road_id": "ROAD_CE",
                    "road_name": "East Central Ave",
                    "distance": 3.4,
                    "speed_limit": 65.0,
                    "traffic_density": 25.0,
                    "road_status": "OPEN",
                    "accident_status": False,
                },
            ),
            (
                "C", "F",
                {
                    "road_id": "ROAD_CF",
                    "road_name": "Hospital Corridor",
                    "distance": 4.9,
                    "speed_limit": 70.0,
                    "traffic_density": 28.0,
                    "road_status": "OPEN",
                    "accident_status": False,
                },
            ),
            (
                "E", "F",
                {
                    "road_id": "ROAD_EF",
                    "road_name": "East Bypass Link",
                    "distance": 3.2,
                    "speed_limit": 60.0,
                    "traffic_density": 22.0,
                    "road_status": "OPEN",
                    "accident_status": False,
                },
            ),
        ]

        for u, v, attrs in edges:
            self.graph.add_edge(u, v, **attrs)

        return self.graph
