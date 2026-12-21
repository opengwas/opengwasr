structure(list(method = "POST", url = "http://localhost:6433/api/variants/rsid", 
    status_code = 202L, headers = structure(list(date = "Mon, 21 Dec 2026 22:21:11 GMT", 
        server = "uvicorn", location = "/api/jobs/4d9052ac", 
        `retry-after` = "3", `x-ogdb-cost-estimate` = "6", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "56d7c894"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"4d9052ac\",\"status_url\":\"/api/jobs/4d9052ac\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:48bc772ab71c6231f90639c1c62edab5dfd4ea61577dd28e507de6f347723fbc\",\"query_hash\":\"sha256:48bc772ab71c6231f90639c1c62edab5dfd4ea61577dd28e507de6f347723fbc\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 9.5e-05, 
    starttransfer = 0.014695, total = 0.014908), cache = new.env(parent = emptyenv())), class = "httr2_response")
