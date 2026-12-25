structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:59:19 GMT", 
        server = "uvicorn", location = "/api/jobs/82cd2ed4", 
        `retry-after` = "7", `x-ogdb-cost-estimate` = "2", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "a346c45f-5e56-4ade-9e53-df3e362f8f56"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"82cd2ed4\",\"status_url\":\"/api/jobs/82cd2ed4\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:01b22543b6b3fbb0a2ddd523ad8f66ba4b662cd1e6781dad1ed83a35975cfd7b\",\"query_hash\":\"sha256:01b22543b6b3fbb0a2ddd523ad8f66ba4b662cd1e6781dad1ed83a35975cfd7b\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000114, 
    starttransfer = 0.021878, total = 0.022094), cache = new.env(parent = emptyenv())), class = "httr2_response")
