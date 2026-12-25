structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:44:58 GMT", 
        server = "uvicorn", location = "/api/jobs/22913343", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "396", 
        `content-type` = "application/json", `x-request-id` = "abc9ab67-8ba6-48a5-9636-25ff5414f950"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"22913343\",\"status_url\":\"/api/jobs/22913343\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:2f267b993dec0596f5adf76aabc8b8c9075fead5db1155e64ef7c445060c0890\",\"query_hash\":\"sha256:2f267b993dec0596f5adf76aabc8b8c9075fead5db1155e64ef7c445060c0890\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000259, 
    starttransfer = 0.068423, total = 0.068558), cache = new.env(parent = emptyenv())), class = "httr2_response")
