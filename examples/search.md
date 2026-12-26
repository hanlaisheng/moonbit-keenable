# Example: search

Build the request with this library, send it with your HTTP stack:

POST https://api.keenable.ai/v1/search
X-API-Key: keen_...
Content-Type: application/json

{"query":"MoonBit language","max_results":5}

Parse each result object with `parse_result`.
