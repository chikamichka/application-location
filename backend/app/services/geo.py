"""Calcul de distance géographique — formule haversine en Python pur.

Décision Phase 2 (brief explicite) : pas de PostGIS. Au volume attendu pour
un MVP (quelques centaines à quelques milliers d'annonces), filtrer en
Python après une requête SQL simple est largement suffisant et évite une
dépendance géospatiale lourde disproportionnée pour ce besoin.
"""

import math

EARTH_RADIUS_KM = 6371.0


def haversine_distance_km(
    lat1: float, lng1: float, lat2: float, lng2: float
) -> float:
    lat1_rad, lng1_rad, lat2_rad, lng2_rad = map(math.radians, [lat1, lng1, lat2, lng2])

    delta_lat = lat2_rad - lat1_rad
    delta_lng = lng2_rad - lng1_rad

    a = (
        math.sin(delta_lat / 2) ** 2
        + math.cos(lat1_rad) * math.cos(lat2_rad) * math.sin(delta_lng / 2) ** 2
    )
    c = 2 * math.asin(math.sqrt(a))

    return EARTH_RADIUS_KM * c
