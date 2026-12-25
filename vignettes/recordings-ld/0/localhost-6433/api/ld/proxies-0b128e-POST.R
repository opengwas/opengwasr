structure(list(method = "POST", url = "http://localhost:6433/api/ld/proxies", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:58:07 GMT", 
        server = "uvicorn", location = "/api/jobs/30f128bb", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "2063ac55-1e72-4b2d-8efe-38f54f0b741c"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"30f128bb\",\"status_url\":\"/api/jobs/30f128bb\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:39846a7ffccc6de573e203475c5a7e142cce08e6ce63c74dbcbda52054e0edb2\",\"query_hash\":\"sha256:39846a7ffccc6de573e203475c5a7e142cce08e6ce63c74dbcbda52054e0edb2\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000183, 
    starttransfer = 0.010454, total = 0.010714), cache = new.env(parent = emptyenv())), class = "httr2_response")
