structure(list(method = "POST", url = "http://localhost:6433/api/variants/rsid", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:22 GMT", 
        server = "uvicorn", location = "/api/jobs/8c9b7b8a", 
        `retry-after` = "5", `x-ogdb-cost-estimate` = "6", `content-length` = "394", 
        `content-type` = "application/json", `x-request-id` = "7e043fe9-9def-42c3-abd4-9ac4b3c46d7c"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"8c9b7b8a\",\"status_url\":\"/api/jobs/8c9b7b8a\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:b92a7632bfdd08378e95b32b5c132e35233ab23f3b11bb94272f9cdb694a55e1\",\"query_hash\":\"sha256:b92a7632bfdd08378e95b32b5c132e35233ab23f3b11bb94272f9cdb694a55e1\",\"existing\":false,\"queue_position\":1,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000186, 
    starttransfer = 0.021411, total = 0.021551), cache = new.env(parent = emptyenv())), class = "httr2_response")
