structure(list(method = "POST", url = "http://localhost:6433/api/ld/reflookup", 
    status_code = 202L, headers = structure(list(date = "Mon, 21 Dec 2026 22:21:16 GMT", 
        server = "uvicorn", location = "/api/jobs/ccbfd3e0", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "372fe6d6"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"ccbfd3e0\",\"status_url\":\"/api/jobs/ccbfd3e0\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:c786521b37dd4ccde70b6e726a0b4d13609ba92f0a69640c672181f7228f13e8\",\"query_hash\":\"sha256:c786521b37dd4ccde70b6e726a0b4d13609ba92f0a69640c672181f7228f13e8\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 9.7e-05, 
    starttransfer = 0.011567, total = 0.011872), cache = new.env(parent = emptyenv())), class = "httr2_response")
