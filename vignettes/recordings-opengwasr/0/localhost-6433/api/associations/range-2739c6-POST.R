structure(list(method = "POST", url = "http://localhost:6433/api/associations/range", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:20 GMT", 
        server = "uvicorn", location = "/api/jobs/2eac2197", 
        `retry-after` = "9", `x-ogdb-cost-estimate` = "5", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "3b41c264-fa84-4d0a-a6e3-90ef501e91f3"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"2eac2197\",\"status_url\":\"/api/jobs/2eac2197\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:f6f61c671beeb1dc8cd436a018729820b4969f822774dfa5a359c7fd375893e4\",\"query_hash\":\"sha256:f6f61c671beeb1dc8cd436a018729820b4969f822774dfa5a359c7fd375893e4\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.4e-05, 
    starttransfer = 0.009224, total = 0.009391), cache = new.env(parent = emptyenv())), class = "httr2_response")
