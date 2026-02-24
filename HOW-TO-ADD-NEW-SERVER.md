# 📝 How to Add a New Server to Multi-Server Monitoring

This guide shows you how to add Server 3, 4, 5, etc. to your monitoring dashboard.

---

## 🎯 What You Need

**On the new server:**
- Docker installed
- Prometheus running
- node_exporter running (for server metrics)
- cAdvisor running (for container metrics)
- Prometheus port (9090) accessible from Server 1

---

## 📋 Step-by-Step Guide

### **Step 1: Set Up Monitoring on the New Server (15 minutes)**

**Option A: If you have the monitoring stack already**

Just make sure these are running:
- Prometheus (port 9090)
- node_exporter (scraped by Prometheus)
- cAdvisor (scraped by Prometheus)

**Option B: If you need to set it up from scratch**

1. **Copy the monitoring stack to the new server:**

```bash
# On your local machine
cd /path/to/Monitoring-System
scp -r . user@NEW_SERVER_IP:/root/Monitoring-System

# SSH to new server
ssh user@NEW_SERVER_IP
cd /root/Monitoring-System

# Start the monitoring stack
docker compose up -d prometheus cadvisor
```

2. **Verify it's working:**

```bash
# Check Prometheus is accessible
curl http://localhost:9090/api/v1/targets

# You should see targets like cadvisor
```

---

### **Step 2: Make Prometheus Accessible from Server 1 (5 minutes)**

**Test accessibility from Server 1:**

```bash
# From Server 1, test if you can reach the new server's Prometheus
curl http://NEW_SERVER_IP:9090/api/v1/status/config
```

**If it works ✅:** Continue to Step 3

**If it fails ❌:** You need to open the firewall:

```bash
# On the new server, allow port 9090
sudo ufw allow 9090/tcp
sudo ufw reload

# Or if using firewalld
sudo firewall-cmd --permanent --add-port=9090/tcp
sudo firewall-cmd --reload
```

---

### **Step 3: Add New Server to Grafana (5 minutes)**

1. **Open Grafana on Server 1:** http://217.154.252.167:3000

2. **Login:** admin / SecurePass2024!

3. **Add Data Source:**
   - Click **Configuration (⚙️)** → **Data sources**
   - Click **"Add data source"**
   - Select **"Prometheus"**

4. **Configure:**
   ```
   Name: Server 3 Prometheus

   URL: http://NEW_SERVER_IP:9090

   Access: Server (default)

   Scrape interval: 15s
   ```

5. **Scroll down** → Click **"Save & test"**

6. ✅ You should see: **"Data source is working"**

---

### **Step 4: Update Multi-Server Dashboard (10 minutes)**

1. **Open the dashboard:**
   - Go to **Dashboards** → **Multi-Server Infrastructure Overview**

2. **Edit dashboard:**
   - Click the **gear icon (⚙️)** at top right
   - Click **"Settings"**
   - You're now in edit mode

3. **Add a new row for Server 3:**
   - Click **"Add" → "Row"**
   - Title: `🖥️ SERVER 3 - NEW_SERVER_IP`
   - Click **"Add"**

4. **Duplicate panels from Server 2:**
   - Find any panel from Server 2 (like "Server 2 CPU")
   - Click the **panel title** → **"More..." → "Duplicate"**
   - Move the duplicated panel to the new Server 3 row
   - **Edit the panel:**
     - Click panel title → **"Edit"**
     - Change **"Data source"** to **"Server 3 Prometheus"**
     - Change **"Title"** to **"Server 3 CPU"**
     - Click **"Apply"**

5. **Repeat for all panels** (CPU, Memory, Disk, Containers)

6. **Update the combined view:**
   - Find the **"CPU Usage - All Servers"** panel
   - Click title → **"Edit"**
   - Click **"+ Query"**
   - **Configure:**
     - Data source: **Server 3 Prometheus**
     - Query: Same as Server 1/2
     - Legend: `Server 3 (NEW_SERVER_IP)`
   - Click **"Apply"**

7. **Save dashboard:**
   - Click **"Save dashboard"** icon (💾) at top
   - Add save message: "Added Server 3"
   - Click **"Save"**

---

## ✅ Verification Checklist

After adding the new server, verify:

- [ ] Can access new server's Prometheus: `http://NEW_SERVER_IP:9090`
- [ ] Data source shows as "working" in Grafana
- [ ] Server 3 panels show metrics (CPU, Memory, Disk)
- [ ] Container metrics appear for Server 3
- [ ] Combined view shows all 3 servers together
- [ ] Auto-refresh is working (wait 30 seconds)

---

## 🎯 Quick Reference Table

| Server | IP Address | Prometheus URL | Grafana Datasource Name |
|--------|------------|----------------|-------------------------|
| Server 1 | 217.154.252.167 | http://217.154.252.167:9090 | Prometheus (default) |
| Server 2 | 74.208.113.3 | http://74.208.113.3:9090 | Server 2 Prometheus |
| Server 3 | xxx.xxx.xxx.xxx | http://xxx.xxx.xxx.xxx:9090 | Server 3 Prometheus |
| Server 4 | xxx.xxx.xxx.xxx | http://xxx.xxx.xxx.xxx:9090 | Server 4 Prometheus |

---

## 🔧 Troubleshooting

### **Problem: "Data source is not working"**

**Solution:**
1. Check firewall: `sudo ufw status`
2. Check Prometheus is running: `docker ps | grep prometheus`
3. Test from Server 1: `curl http://NEW_SERVER_IP:9090/-/healthy`

---

### **Problem: "No data in panels"**

**Solution:**
1. Check the queries are correct (compare with working server)
2. Verify data source is selected correctly in panel
3. Check Prometheus has metrics: Open `http://NEW_SERVER_IP:9090/graph`
4. Try query manually: `node_cpu_seconds_total`

---

### **Problem: "Panels show data but wrong server"**

**Solution:**
- Make sure you selected the correct datasource in the panel
- Each server's panels should use that server's datasource
- Server 1 → "Prometheus"
- Server 2 → "Server 2 Prometheus"
- Server 3 → "Server 3 Prometheus"

---

## 📚 What Each Component Does

**Prometheus:**
- Collects and stores metrics
- Runs on each server independently
- Port 9090

**node_exporter:**
- Exposes server metrics (CPU, RAM, Disk)
- Prometheus scrapes it
- Port 9100

**cAdvisor:**
- Exposes container metrics
- Prometheus scrapes it
- Port 8080

**Grafana:**
- Visualizes metrics from all Prometheus instances
- Only needs to run on ONE server (Server 1)
- Connects to all Prometheus instances

---

## 🎉 You're Done!

Your dashboard now shows all servers in one view!

**To add even more servers:**
- Repeat Steps 1-4 for each new server
- It gets easier each time!

**Questions?**
- Check existing server configs as reference
- Compare working panels with new panels
- Verify datasource names match exactly

---

## 📊 Expected Result

After adding all servers, your dashboard will show:

```
╔════════════════════════════════════════════════════════╗
║  Multi-Server Infrastructure Overview                  ║
╠════════════════════════════════════════════════════════╣
║  🖥️ SERVER 1 - 217.154.252.167                        ║
║  [CPU: 45%] [RAM: 60%] [Disk: 70%] [Containers...]   ║
╠════════════════════════════════════════════════════════╣
║  🖥️ SERVER 2 - 74.208.113.3                           ║
║  [CPU: 30%] [RAM: 50%] [Disk: 65%] [Containers...]   ║
╠════════════════════════════════════════════════════════╣
║  🖥️ SERVER 3 - NEW_SERVER_IP                          ║
║  [CPU: 55%] [RAM: 75%] [Disk: 80%] [Containers...]   ║
╠════════════════════════════════════════════════════════╣
║  📊 COMBINED VIEW - ALL SERVERS                        ║
║  [CPU graph with 3 lines] [Memory graph with 3 lines] ║
╚════════════════════════════════════════════════════════╝
```

**All in ONE dashboard! 🎉**
