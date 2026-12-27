import json
import logging
from datetime import UTC, datetime

import uvicorn


class JsonFormatter(logging.Formatter):
    def format(self, record):
        event = {
            "timestamp": datetime.fromtimestamp(record.created, UTC).isoformat(),
            "level": record.levelname.lower(),
            "service": "radio-service",
            "event": getattr(record, "event", record.name),
            "message": record.getMessage(),
        }
        for field in ("method", "route", "status", "duration_ms"):
            if hasattr(record, field):
                event[field] = getattr(record, field)
        if record.exc_info and record.exc_info[0]:
            event["error_type"] = record.exc_info[0].__name__
        return json.dumps(event, ensure_ascii=False)


if __name__ == "__main__":
    uvicorn.run(
        "radio_service.app:create_app",
        factory=True,
        host="0.0.0.0",
        port=8000,
        access_log=False,
        log_config={
            "version": 1,
            "disable_existing_loggers": False,
            "formatters": {"json": {"()": JsonFormatter}},
            "handlers": {"stdout": {
                "class": "logging.StreamHandler", "formatter": "json", "stream": "ext://sys.stdout",
            }},
            "root": {"level": "INFO", "handlers": ["stdout"]},
        },
    )
