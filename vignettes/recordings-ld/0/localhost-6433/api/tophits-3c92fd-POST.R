structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:59:49 GMT", 
        server = "uvicorn", location = "/api/jobs/701a90d5", 
        `retry-after` = "23", `x-ogdb-cost-estimate` = "5", `content-length` = "398", 
        `content-type` = "application/json", `x-request-id` = "8a8f9012-0ada-46e4-a7c5-33d7f98a715d"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"701a90d5\",\"status_url\":\"/api/jobs/701a90d5\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:4e037baf880f47c614b8409dc508dbf5395530fe3d2cd6c120ef9812dd9b30a9\",\"query_hash\":\"sha256:4e037baf880f47c614b8409dc508dbf5395530fe3d2cd6c120ef9812dd9b30a9\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000116, 
    starttransfer = 0.010923, total = 0.011032), cache = new.env(parent = emptyenv())), class = "httr2_response")
