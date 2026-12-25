structure(list(method = "POST", url = "http://localhost:6433/api/ld/proxies", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:21 GMT", 
        server = "uvicorn", location = "/api/jobs/b080880b", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "396", 
        `content-type` = "application/json", `x-request-id` = "5997974c-09f0-4caa-9188-932c681300f6"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"b080880b\",\"status_url\":\"/api/jobs/b080880b\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:39846a7ffccc6de573e203475c5a7e142cce08e6ce63c74dbcbda52054e0edb2\",\"query_hash\":\"sha256:39846a7ffccc6de573e203475c5a7e142cce08e6ce63c74dbcbda52054e0edb2\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.00015, 
    starttransfer = 0.023145, total = 0.023353), cache = new.env(parent = emptyenv())), class = "httr2_response")
