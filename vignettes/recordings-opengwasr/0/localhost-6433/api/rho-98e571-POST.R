structure(list(method = "POST", url = "http://localhost:6433/api/rho", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:49 GMT", 
        server = "uvicorn", location = "/api/jobs/10eb88a6", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "396", 
        `content-type` = "application/json", `x-request-id` = "e2572871-54d2-495d-a67a-02cda7518fe4"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"10eb88a6\",\"status_url\":\"/api/jobs/10eb88a6\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:6e16b930f6d2b51f67ba910c9731a2ef544974662d889df2d7431553023feb21\",\"query_hash\":\"sha256:6e16b930f6d2b51f67ba910c9731a2ef544974662d889df2d7431553023feb21\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 9.8e-05, 
    starttransfer = 0.011815, total = 0.012006), cache = new.env(parent = emptyenv())), class = "httr2_response")
