structure(list(method = "POST", url = "http://localhost:6433/api/variants/rsid", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:47 GMT", 
        server = "uvicorn", location = "/api/jobs/171ed532", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "c812db9b-01f3-41f4-bcb4-6a40633f3a2c"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"171ed532\",\"status_url\":\"/api/jobs/171ed532\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:e4587e3a42a360ba85dd4c124145168b302ac52c52ef02d89219f8eeb0299a4f\",\"query_hash\":\"sha256:e4587e3a42a360ba85dd4c124145168b302ac52c52ef02d89219f8eeb0299a4f\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000113, 
    starttransfer = 0.013134, total = 0.013225), cache = new.env(parent = emptyenv())), class = "httr2_response")
