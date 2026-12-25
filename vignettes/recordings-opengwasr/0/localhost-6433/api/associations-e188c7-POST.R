structure(list(method = "POST", url = "http://localhost:6433/api/associations", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:17 GMT", 
        server = "uvicorn", location = "/api/jobs/ea441cdf", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "d2c2fcfc-8d53-4f8a-934a-871c99ada4c9"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"ea441cdf\",\"status_url\":\"/api/jobs/ea441cdf\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:6c4f9d50e09ab3bae25b86c82485dee67a4ac93184542a9b948456a3049bdf05\",\"query_hash\":\"sha256:6c4f9d50e09ab3bae25b86c82485dee67a4ac93184542a9b948456a3049bdf05\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.3e-05, 
    starttransfer = 0.009936, total = 0.010186), cache = new.env(parent = emptyenv())), class = "httr2_response")
