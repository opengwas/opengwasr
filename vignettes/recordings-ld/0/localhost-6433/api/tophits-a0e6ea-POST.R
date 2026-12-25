structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 11:00:12 GMT", 
        server = "uvicorn", location = "/api/jobs/e1c2b85b", 
        `retry-after` = "15", `x-ogdb-cost-estimate` = "4", `content-length` = "398", 
        `content-type` = "application/json", `x-request-id` = "0cef7c7a-4a87-4e51-8110-4d8bb68264ba"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"e1c2b85b\",\"status_url\":\"/api/jobs/e1c2b85b\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:e465df678963057475cea6cd6d8e84716559836fbed1ee3819c3d9d914cc7365\",\"query_hash\":\"sha256:e465df678963057475cea6cd6d8e84716559836fbed1ee3819c3d9d914cc7365\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 7.9e-05, 
    starttransfer = 0.010096, total = 0.010303), cache = new.env(parent = emptyenv())), class = "httr2_response")
