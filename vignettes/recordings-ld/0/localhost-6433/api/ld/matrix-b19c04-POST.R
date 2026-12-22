structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Mon, 21 Dec 2026 22:21:08 GMT", 
        server = "uvicorn", location = "/api/jobs/351eb0ec", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "d69265bc"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"351eb0ec\",\"status_url\":\"/api/jobs/351eb0ec\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:dc071901733e5343ae40429c2e8ba5639baececca90ac48b60421c23daadbf52\",\"query_hash\":\"sha256:dc071901733e5343ae40429c2e8ba5639baececca90ac48b60421c23daadbf52\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.6e-05, 
    starttransfer = 0.012145, total = 0.012401), cache = new.env(parent = emptyenv())), class = "httr2_response")
