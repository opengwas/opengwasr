structure(list(method = "POST", url = "http://localhost:6433/api/variants/rsid", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:15 GMT", 
        server = "uvicorn", location = "/api/jobs/fca2d5fd", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "c7c7e612-bff2-4f60-87cf-d302c296a8d8"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"fca2d5fd\",\"status_url\":\"/api/jobs/fca2d5fd\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:fedd21fecea16f21a1287758cfe3ae020412f04bdeb60ebfb750b2e14051eee3\",\"query_hash\":\"sha256:fedd21fecea16f21a1287758cfe3ae020412f04bdeb60ebfb750b2e14051eee3\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.2e-05, 
    starttransfer = 0.011143, total = 0.01126), cache = new.env(parent = emptyenv())), class = "httr2_response")
