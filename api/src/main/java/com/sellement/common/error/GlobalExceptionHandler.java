package com.sellement.common.error;

import jakarta.servlet.http.HttpServletRequest;
import java.net.URI;
import java.util.List;
import org.jspecify.annotations.Nullable;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.context.request.ServletWebRequest;
import org.springframework.web.context.request.WebRequest;
import org.springframework.web.servlet.mvc.method.annotation.ResponseEntityExceptionHandler;

/**
 * 모든 컨트롤러에서 나온 예외를 한 곳에서 받아 ProblemDetail(RFC 9457) 응답으로 바꾼다.
 *
 * <p>응답 형식: docs/05-api.md 1.4절. {@code code}에는 {@link ErrorCode} 이름을 넣는다.
 *
 * <p>{@link ResponseEntityExceptionHandler}를 상속해서, 스프링 MVC 표준 예외(지원하지 않는 메서드,
 * 잘못된 Content-Type, 검증 실패 등)도 ProblemDetail로 응답한다. 그중 검증 실패만 고쳐서
 * 필드별 {@code errors}를 붙인다.
 */
@RestControllerAdvice
public class GlobalExceptionHandler extends ResponseEntityExceptionHandler {

    private static final Logger log = LoggerFactory.getLogger(GlobalExceptionHandler.class);

    /** 글자 → 숫자처럼 값 변환부터 실패했을 때 보여 줄 문구 (내부 타입 이름이 나가지 않게) */
    private static final String TYPE_MISMATCH_MESSAGE = "올바른 형식이 아닙니다.";

    /**
     * 요청 추적 ID를 꺼낼 MDC 키. #8 요청 추적 ID 필터가 같은 키로 값을 넣는다.
     * 값이 없으면(필터 전) 응답에 traceId를 넣지 않는다.
     */
    static final String TRACE_ID_KEY = "traceId";

    /** 업무 규칙 위반: ErrorCode의 HTTP 상태와 메시지로 응답한다 */
    @ExceptionHandler(BusinessException.class)
    public ProblemDetail handleBusiness(BusinessException e, HttpServletRequest request) {
        return createProblem(e.getErrorCode(), e.getMessage(), request.getRequestURI());
    }

    /**
     * 예상하지 못한 오류: 다른 처리기가 받지 못한 모든 예외.
     * 원인(예외 메시지, 스택 트레이스)은 로그에만 남기고, 응답에는 정해진 문구만 보낸다.
     */
    @ExceptionHandler(Exception.class)
    public ProblemDetail handleUnexpected(Exception e, HttpServletRequest request) {
        log.error("예상하지 못한 오류: {} {}", request.getMethod(), request.getRequestURI(), e);
        ErrorCode errorCode = ErrorCode.INTERNAL_ERROR;
        return createProblem(errorCode, errorCode.getMessage(), request.getRequestURI());
    }

    /** 입력값 검증 실패(@Valid): 400 + 필드별 사유 목록 */
    @Override
    protected @Nullable ResponseEntity<Object> handleMethodArgumentNotValid(
            MethodArgumentNotValidException ex, HttpHeaders headers, HttpStatusCode status, WebRequest request) {

        List<FieldErrorResponse> errors = ex.getBindingResult().getFieldErrors().stream()
                .map(fieldError -> new FieldErrorResponse(fieldError.getField(), messageOf(fieldError)))
                .toList();

        ErrorCode errorCode = ErrorCode.VALIDATION_FAILED;
        ProblemDetail problem = createProblem(errorCode, errorCode.getMessage(), pathOf(request));
        problem.setProperty("errors", errors);

        return handleExceptionInternal(ex, problem, headers, errorCode.getStatus(), request);
    }

    /** 응답 공통 모양: status, detail, instance(요청 경로), code, traceId(있을 때만) */
    private ProblemDetail createProblem(ErrorCode errorCode, String detail, String path) {
        ProblemDetail problem = ProblemDetail.forStatusAndDetail(errorCode.getStatus(), detail);
        problem.setInstance(URI.create(path));
        problem.setProperty("code", errorCode.name());

        String traceId = MDC.get(TRACE_ID_KEY);
        if (traceId != null) {
            problem.setProperty("traceId", traceId);
        }
        return problem;
    }

    /** 변환 실패(바인딩 실패)면 우리 문구, 검사 실패(@NotBlank 등)면 검사기의 메시지 */
    private @Nullable String messageOf(FieldError fieldError) {
        return fieldError.isBindingFailure() ? TYPE_MISMATCH_MESSAGE : fieldError.getDefaultMessage();
    }

    private String pathOf(WebRequest request) {
        return ((ServletWebRequest) request).getRequest().getRequestURI();
    }

    /** 검증 실패 필드 하나: 어느 칸이, 왜 */
    public record FieldErrorResponse(String field, @Nullable String message) {
    }
}
