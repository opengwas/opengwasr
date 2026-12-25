structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 400L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:15 GMT", 
        server = "uvicorn", `content-length` = "366", `content-type` = "application/json", 
        `x-request-id` = "89061b16-086e-436a-a671-03350b20472d"), class = "httr2_headers"), 
    body = charToRaw("{\"error\":\"unsupported_threshold\",\"message\":\"threshold must be at most 0.0005, the loosest p-value the Top-Hit Index of OGS-00011 holds\",\"indexed_thresholds\":[5e-08,5e-06,0.0005],\"detail\":{\"error\":\"unsupported_threshold\",\"message\":\"threshold must be at most 0.0005, the loosest p-value the Top-Hit Index of OGS-00011 holds\",\"indexed_thresholds\":[5e-08,5e-06,0.0005]}}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.2e-05, 
    starttransfer = 0.004234, total = 0.004255), cache = new.env(parent = emptyenv())), class = "httr2_response")
