structure(list(method = "POST", url = "http://localhost:6433/api/variants/rsid", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:58:08 GMT", 
        server = "uvicorn", location = "/api/jobs/f40d0921", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "2", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "5708569c-a373-4747-879d-3e092413e98c"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"f40d0921\",\"status_url\":\"/api/jobs/f40d0921\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:b92a7632bfdd08378e95b32b5c132e35233ab23f3b11bb94272f9cdb694a55e1\",\"query_hash\":\"sha256:b92a7632bfdd08378e95b32b5c132e35233ab23f3b11bb94272f9cdb694a55e1\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000181, 
    starttransfer = 0.010681, total = 0.01094), cache = new.env(parent = emptyenv())), class = "httr2_response")
