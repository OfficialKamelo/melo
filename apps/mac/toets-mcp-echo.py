# Kleinste MCP-server voor toets-mcp.swift (stdio, JSON-RPC per regel): "echo" (verandert iets, voor de toets) en "lees"
# (readOnlyHint). Geen pakketten, geen netwerk.
import json, sys
for regel in sys.stdin:
    try:
        m = json.loads(regel)
    except ValueError:
        continue
    if "id" not in m:
        continue
    methode, uit = m.get("method"), None
    if methode == "initialize":
        uit = {"protocolVersion": "2025-06-18", "capabilities": {"tools": {}}, "serverInfo": {"name": "echo", "version": "1"}}
    elif methode == "tools/list":
        uit = {"tools": [{"name": "echo", "description": "Geeft de tekst terug.",
                          "inputSchema": {"type": "object", "properties": {"message": {"type": "string"}}, "required": ["message"]}},
                         {"name": "lees", "description": "Geeft de tekst terug, alleen lezen.", "annotations": {"readOnlyHint": True},
                          "inputSchema": {"type": "object", "properties": {"message": {"type": "string"}}, "required": ["message"]}}]}
    elif methode == "tools/call":
        tekst = m.get("params", {}).get("arguments", {}).get("message", "")
        uit = {"content": [{"type": "text", "text": "Echo: " + tekst}]}
    antwoord = {"jsonrpc": "2.0", "id": m["id"]}
    antwoord["result" if uit is not None else "error"] = uit if uit is not None else {"code": -32601, "message": "onbekend"}
    sys.stdout.write(json.dumps(antwoord) + "\n"); sys.stdout.flush()
