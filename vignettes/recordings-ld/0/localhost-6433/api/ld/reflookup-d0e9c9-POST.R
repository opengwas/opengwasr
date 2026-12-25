structure(list(method = "POST", url = "http://localhost:6433/api/ld/reflookup", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:36 GMT", 
        server = "uvicorn", location = "/api/jobs/56dcd291", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "dc16528e-d98b-43e3-8348-68ed09034539"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"56dcd291\",\"status_url\":\"/api/jobs/56dcd291\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:c786521b37dd4ccde70b6e726a0b4d13609ba92f0a69640c672181f7228f13e8\",\"query_hash\":\"sha256:c786521b37dd4ccde70b6e726a0b4d13609ba92f0a69640c672181f7228f13e8\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000165, 
    starttransfer = 0.02767, total = 0.027786), cache = new.env(parent = emptyenv())), class = "httr2_response")
