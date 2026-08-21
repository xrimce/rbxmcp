import os
from pydantic import BaseModel

class Config(BaseModel):
    HOST: str = os.getenv("RBXMCP_HOST", "0.0.0.0")
    PORT: int = int(os.getenv("RBXMCP_PORT", "8765"))
    TIMEOUT_SECONDS: float = float(os.getenv("RBXMCP_TIMEOUT", "25.0"))
    SECRET_TOKEN: str = os.getenv("RBXMCP_SECRET", "")
    LOG_LEVEL: str = os.getenv("RBXMCP_LOG_LEVEL", "INFO")
    ALLOW_ARBITRARY_EXECUTION: bool = os.getenv("RBXMCP_ALLOW_EXEC", "true").lower() in ("true", "1", "yes")

config = Config()
