structure(list(method = "POST", url = "http://localhost:6433/api/ld/proxies", 
    status_code = 202L, headers = structure(list(date = "Mon, 21 Dec 2026 22:21:10 GMT", 
        server = "uvicorn", location = "/api/jobs/fafddad8", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "c9ea84e5"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"fafddad8\",\"status_url\":\"/api/jobs/fafddad8\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:39846a7ffccc6de573e203475c5a7e142cce08e6ce63c74dbcbda52054e0edb2\",\"query_hash\":\"sha256:39846a7ffccc6de573e203475c5a7e142cce08e6ce63c74dbcbda52054e0edb2\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.5e-05, 
    starttransfer = 0.011313, total = 0.011398), cache = new.env(parent = emptyenv())), class = "httr2_response")
