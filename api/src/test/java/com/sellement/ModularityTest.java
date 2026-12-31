package com.sellement;

import org.junit.jupiter.api.Test;
import org.springframework.modulith.core.ApplicationModules;
import org.springframework.modulith.docs.Documenter;

/**
 * 모듈 경계 검사 (docs/06-architecture.md 2.3 MOD-R1·R4, 2.5).
 *
 * <p>{@code com.sellement} 바로 아래 패키지 하나 = 모듈 하나로 본다. 스프링을 띄우지 않고
 * 컴파일된 클래스의 import 관계만 읽어서 검사한다 (DB 없이 돈다).
 */
class ModularityTest {

    private final ApplicationModules modules = ApplicationModules.of(SellementApiApplication.class);

    @Test
    void 모듈_경계를_지킨다() {
        // 다른 모듈의 내부 패키지를 쓰거나, 모듈끼리 순환 의존하면 실패한다
        modules.verify();
    }

    @Test
    void 모듈_구조_문서를_만든다() {
        // api/build/spring-modulith-docs/ 에 모듈 그림(PlantUML)과 설명 문서가 생긴다
        new Documenter(modules).writeDocumentation();
    }
}
