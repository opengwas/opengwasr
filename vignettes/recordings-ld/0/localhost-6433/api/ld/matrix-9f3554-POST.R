structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Mon, 21 Dec 2026 22:21:06 GMT", 
        server = "uvicorn", location = "/api/jobs/b62ff0a3", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "00254d7a"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"b62ff0a3\",\"status_url\":\"/api/jobs/b62ff0a3\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:56f4de513ec54cef8bdf5021fd22d7bd96335b417a6913749abd2defc305e9da\",\"query_hash\":\"sha256:56f4de513ec54cef8bdf5021fd22d7bd96335b417a6913749abd2defc305e9da\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8e-05, 
    starttransfer = 0.011042, total = 0.011143), cache = new.env(parent = emptyenv())), class = "httr2_response")
