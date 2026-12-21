structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 202L, headers = structure(list(date = "Mon, 21 Dec 2026 22:21:04 GMT", 
        server = "uvicorn", location = "/api/jobs/e2a57b70", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "396", 
        `content-type` = "application/json", `x-request-id` = "da7ce414"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"e2a57b70\",\"status_url\":\"/api/jobs/e2a57b70\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:4eaded5d77c2b23b177b2dd230a87eec7db0f69f0faea366b810e2f06ad1ccf0\",\"query_hash\":\"sha256:4eaded5d77c2b23b177b2dd230a87eec7db0f69f0faea366b810e2f06ad1ccf0\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 9.8e-05, 
    starttransfer = 0.018602, total = 0.018802), cache = new.env(parent = emptyenv())), class = "httr2_response")
