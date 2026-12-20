# Network and Servers
@symbol: network
@section: Connections
@keywords: SMB, AFP, server, share, NAS, connect, disconnect, FTP, SFTP, FTPS, FileZilla, keychain, password, upload

## Shares on the local network

Under **Network** in the sidebar you see servers on the local network (e.g. a NAS, other Macs). A click connects and opens the share in the active pane – the macOS dialog takes care of signing in and choosing a share.

- **Connect to Server**: {{key:connectServer}}, an address like `smb://nas.local/Data`
- **Disconnect**: right-click the share in the sidebar

> On first launch macOS asks whether TwinPanes may access the local network – this is needed to find servers.

## FTP and SFTP

TwinPanes can show an FTP, FTPS or SFTP server directly in one of the two panes.

1. {{key:connectRemote}} opens the connection manager.
2. Add a connection (server, user, password, start folder) – passwords are stored safely in the keychain.
3. Open it: the active pane now shows the server.

In the server pane, the usual works: double-click opens folders, {{key:copy}} / {{key:move}} download or upload (the other pane is the counterpart), {{key:rename}} renames, {{key:newFolder}} creates folders, {{key:trash}} deletes on the server. Dragging files into the server pane uploads them. The context menu of selected files offers **Upload to …** (when the other pane shows a server) or **Upload to Server** – the chosen server then opens in the other pane and the files go to its start folder. **Disconnect** in the pane header returns to the local folder.

Saved connections are also listed in the sidebar under **FTP/SFTP** (the section can be collapsed – if you don't see it, click its heading). Right-click a server and choose **Remove …** to delete the saved connection and its password in the keychain; the files on the server are not touched.

### Import from FileZilla

The connection manager can import the servers from FileZilla's Site Manager – including saved passwords (they are moved to the keychain).
