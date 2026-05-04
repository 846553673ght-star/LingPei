package com.lingpei;

import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.core.env.Environment;

@Slf4j
@SpringBootApplication
public class LingPeiApplication {

    public static void main(String[] args) {
        SpringApplication.run(LingPeiApplication.class, args);
    }

    @EventListener(ApplicationReadyEvent.class)
    public void onReady(ApplicationReadyEvent event) {
        Environment env = event.getApplicationContext().getEnvironment();
        String port = env.getProperty("server.port", "82");
        String contextPath = env.getProperty("server.servlet.context-path", "");
        long startupTime = event.getApplicationContext().getStartupDate();
        long elapsed = System.currentTimeMillis() - startupTime;

        log.info("========================================");
        log.info("  LingPei 灵配 启动成功！");
        log.info("  端口: {}", port);
        log.info("  API:  http://localhost:{}{}", port, contextPath);
        log.info("  耗时: {} ms", elapsed);
        log.info("========================================");
    }
}
