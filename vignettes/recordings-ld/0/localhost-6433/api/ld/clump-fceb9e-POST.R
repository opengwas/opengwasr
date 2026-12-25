structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:22 GMT", 
        server = "uvicorn", location = "/api/jobs/5128be18", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "c42ca166-881e-4f93-9fb8-192859a8c644"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"5128be18\",\"status_url\":\"/api/jobs/5128be18\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:4eaded5d77c2b23b177b2dd230a87eec7db0f69f0faea366b810e2f06ad1ccf0\",\"query_hash\":\"sha256:4eaded5d77c2b23b177b2dd230a87eec7db0f69f0faea366b810e2f06ad1ccf0\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000109, 
    starttransfer = 0.01982, total = 0.020102), cache = new.env(parent = emptyenv())), class = "httr2_response")
