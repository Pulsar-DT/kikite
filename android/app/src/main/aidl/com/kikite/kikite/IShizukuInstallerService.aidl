package com.kikite.kikite;

import android.os.ParcelFileDescriptor;

interface IShizukuInstallerService {
    void destroy() = 16777114;
    String installFromFd(in ParcelFileDescriptor pfd, long sizeBytes) = 1;
}
