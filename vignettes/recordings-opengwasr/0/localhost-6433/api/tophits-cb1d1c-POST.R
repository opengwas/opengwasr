structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:13 GMT", 
        server = "uvicorn", location = "/api/jobs/93824252", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "2", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "69786767-3340-4e21-ab0d-7c11c916f52d"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"93824252\",\"status_url\":\"/api/jobs/93824252\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:a743ad5bee5fe98626c7081c872ef6f43cdcb646619c55e0ace72777f4548065\",\"query_hash\":\"sha256:a743ad5bee5fe98626c7081c872ef6f43cdcb646619c55e0ace72777f4548065\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.1e-05, 
    starttransfer = 0.009881, total = 0.010123), cache = new.env(parent = emptyenv())), class = "httr2_response")
