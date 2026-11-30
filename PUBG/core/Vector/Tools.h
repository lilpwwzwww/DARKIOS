#pragma once

#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <iostream>
#include <string>
#include <sys/stat.h>
#include <unistd.h>

namespace Tools {
    bool Read(const void *addr, void *buffer, size_t length);
    bool Write(void *addr, const void *buffer, size_t length);
    std::string RandomString(int len);
    std::string CalcMD5(const std::string &s);
    std::string CalcSHA256(const std::string &s);
}
