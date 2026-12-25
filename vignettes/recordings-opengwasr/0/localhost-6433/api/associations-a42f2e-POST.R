structure(list(method = "POST", url = "http://localhost:6433/api/associations", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:58 GMT", 
        server = "uvicorn", location = "/api/jobs/bdf2b1d9", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "a11d4e44-20ed-4007-b58b-533f654ecdef"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"bdf2b1d9\",\"status_url\":\"/api/jobs/bdf2b1d9\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:17cd65e4a304fe904543a8bd005d90fd2bdd7dda2d750be8a372d62b20e6a500\",\"query_hash\":\"sha256:17cd65e4a304fe904543a8bd005d90fd2bdd7dda2d750be8a372d62b20e6a500\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.00013, 
    starttransfer = 0.027967, total = 0.028059), cache = new.env(parent = emptyenv())), class = "httr2_response")
