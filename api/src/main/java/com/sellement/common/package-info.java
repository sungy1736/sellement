/**
 * 공통: 설정, 에러 처리, 보안, 페이징, 시간
 * <p>
 * 모든 업무 모듈이 쓰는 공통 모듈이라 <b>열린 모듈(OPEN)</b>로 둔다. 하위 패키지(error, web, config)까지
 * 다른 모듈이 쓸 수 있다. common은 업무 모듈에 의존하지 않는다.
 * <p>
 * 모듈 구조와 경계 규칙: docs/06-architecture.md 2절
 */
@ApplicationModule(type = ApplicationModule.Type.OPEN)
package com.sellement.common;

import org.springframework.modulith.ApplicationModule;
