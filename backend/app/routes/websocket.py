import asyncio
from datetime import datetime
from typing import Any, Dict, List
from fastapi import APIRouter, WebSocket, WebSocketDisconnect
from app.core.logging import logger

router = APIRouter()

# Active WebSocket clients subscribed to /ws/live
active_connections: List[WebSocket] = []


@router.websocket("/live")
async def websocket_endpoint(websocket: WebSocket):
    await websocket.accept()
    active_connections.append(websocket)
    logger.info(f"WebSocket client connected. Total: {len(active_connections)}")
    await websocket.send_json({
        "event": "CONNECTED",
        "city": "Sahiwal, Punjab, Pakistan",
        "timestamp": datetime.utcnow().isoformat(),
    })
    try:
        while True:
            data = await websocket.receive_text()
            await websocket.send_json({
                "event": "ACK",
                "echo": data,
                "timestamp": datetime.utcnow().isoformat(),
            })
    except WebSocketDisconnect:
        if websocket in active_connections:
            active_connections.remove(websocket)
        logger.info(f"WebSocket client disconnected. Total: {len(active_connections)}")
    except Exception as e:
        if websocket in active_connections:
            active_connections.remove(websocket)
        logger.error(f"WebSocket connection error: {str(e)}")


async def broadcast_update(payload: Dict[str, Any]) -> None:
    """Broadcasts live VANET simulation / ML / Police / Accident events to all WebSocket clients."""
    for connection in list(active_connections):
        try:
            await connection.send_json(payload)
        except Exception:
            if connection in active_connections:
                active_connections.remove(connection)


def schedule_broadcast(event_type: str, data: Dict[str, Any]) -> None:
    """Thread-safe bridge allowing synchronous FastAPI route handlers to push WebSocket updates."""
    if not active_connections:
        return
    envelope = {
        "event": event_type,
        "timestamp": datetime.utcnow().isoformat(),
        "data": data,
    }
    try:
        loop = asyncio.get_running_loop()
        loop.create_task(broadcast_update(envelope))
    except RuntimeError:
        # Called inside a worker thread or sync test runner without a running loop
        try:
            asyncio.run(broadcast_update(envelope))
        except Exception:
            pass
