structure(list(method = "POST", url = "http://localhost:6433/api/associations", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:57 GMT", 
        server = "uvicorn", location = "/api/jobs/14b16a7b", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "2", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "ce9daff3-81c9-480b-b1e8-8a7808e020f8"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"14b16a7b\",\"status_url\":\"/api/jobs/14b16a7b\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:81ee739094b8e127477bf3e7302866f5cba934f535043fc8a8afa3220c101505\",\"query_hash\":\"sha256:81ee739094b8e127477bf3e7302866f5cba934f535043fc8a8afa3220c101505\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 9.5e-05, 
    starttransfer = 0.027048, total = 0.02714), cache = new.env(parent = emptyenv())), class = "httr2_response")
