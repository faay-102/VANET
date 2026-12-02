from typing import Dict, Any


class BehaviorAnalyzer:
    """
    Evaluates kinematic and communication consistency scores (0 to 100)
    from either raw 21 VeReMi BSM kinematic features or legacy anomaly indicators.
    """

    def analyze_speed_consistency(self, features: Dict[str, Any]) -> float:
        """Evaluates speed & acceleration physical plausibility (0 to 100)."""
        legacy_anomaly = float(features.get("speed_anomaly_score", 0.0) or 0.0)
        if legacy_anomaly > 0.0:
            penalty = min(legacy_anomaly * 20.0, 100.0)
            return max(100.0 - penalty, 0.0)

        penalty = 0.0
        accel = abs(float(features.get("acceleration_magnitude", 0.0) or 0.0))
        delta_spd = abs(float(features.get("delta_spd_magnitude", 0.0) or 0.0))
        spd2 = abs(float(features.get("speed_mag2", 0.0) or 0.0))

        # Passenger vehicles rarely exceed 8 m/s^2 acceleration or 40 m/s (~144 km/h) in city corridors
        if accel > 8.0:
            penalty += min((accel - 8.0) * 4.5, 60.0)
        if delta_spd > 8.0:
            penalty += min((delta_spd - 8.0) * 3.5, 35.0)
        if spd2 > 36.0:
            penalty += min((spd2 - 36.0) * 4.0, 40.0)

        return round(max(100.0 - min(penalty, 100.0), 0.0), 2)

    def analyze_position_consistency(self, features: Dict[str, Any]) -> float:
        """Evaluates spatial dead-reckoning & displacement consistency (0 to 100)."""
        legacy_pos = float(features.get("position_anomaly_score", 0.0) or 0.0)
        legacy_gps = float(features.get("GPS_consistency", 0.0) or 0.0)
        max_legacy = max(legacy_pos, legacy_gps)
        if max_legacy > 0.0:
            penalty = min(max_legacy * 20.0, 100.0)
            return max(100.0 - penalty, 0.0)

        penalty = 0.0
        pos_residual = abs(float(features.get("pos_residual", 0.0) or 0.0))
        delta_pos = abs(float(features.get("delta_pos_magnitude", 0.0) or 0.0))
        spd2 = abs(float(features.get("speed_mag2", 0.0) or 0.0))

        # Dead-reckoning residual mismatch between expected and claimed GPS position
        if pos_residual > 2.0:
            penalty += min((pos_residual - 2.0) * 8.0, 75.0)

        # Classic VeReMi Attack 16 (EventualStop): claims moving speed while displacement is frozen
        if spd2 > 4.0 and delta_pos < 0.5:
            penalty += 45.0

        return round(max(100.0 - min(penalty, 100.0), 0.0), 2)

    def analyze_communication_behavior(self, features: Dict[str, Any]) -> float:
        """Evaluates V2V beacon interval regularity and communication compliance (0 to 100)."""
        freq_anomaly = float(features.get("message_frequency_anomaly", 0.0) or 0.0)
        comm_score = float(features.get("communication_behavior_score", 0.0) or 0.0)
        if freq_anomaly > 0.0 or comm_score > 2.0:
            penalty = max(freq_anomaly * 50.0, comm_score * 10.0)
            return max(100.0 - penalty, 0.0)

        # Evaluate VeReMi inter-packet timing (normal BSM delta_t is ~0.1s - 2.0s)
        if "delta_t" in features:
            delta_t = float(features.get("delta_t", 1.0) or 1.0)
            if delta_t < 0.05:
                return 35.0  # Possible DoS / flooding burst
            if delta_t > 5.0:
                return 65.0  # Stale / replay beacon interval

        return 100.0
